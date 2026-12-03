terraform {
  required_version = ">= 1.5"
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = ">= 5"
    }
  }
}

provider "oci" {
  tenancy_ocid = var.tenancy_ocid
  region       = var.region
}

########## VCN ##########
# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_vcn
#
# 構成図の「OCI Tokyo Region」の一番外側の点線枠（VCN 10.1.0.0/16）に対応する。
# cidr_block（単数）は非推奨のため、現行の cidr_blocks（リスト）で指定する。

resource "oci_core_vcn" "this" {
  compartment_id = var.compartment_id
  cidr_blocks    = [var.vcn_cidr]
  display_name   = "tyo-test-vcn"
}

########## サブネット ##########
# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_subnet
#
# 構成図の「Private Subnet 10.1.0.0/24」に対応する。
# prohibit_public_ip_on_vnic = true にすることで、このサブネットに作るVM等にパブリックIPを持たせない
# （＝「プライベート」サブネットとして扱う）。

resource "oci_core_subnet" "private" {
  compartment_id             = var.compartment_id
  vcn_id                     = oci_core_vcn.this.id
  cidr_block                 = var.subnet_cidr
  display_name               = "tyo-test-subnet-private"
  prohibit_public_ip_on_vnic = true

  route_table_id    = oci_core_route_table.private.id
  security_list_ids = [oci_core_security_list.private.id]
}

########## インスタンス ##########
# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_instance
#
# 構成図の「Virtual Machine」に対応する。プライベートサブネットに配置するため
# create_vnic_details の assign_public_ip は false にする（パブリックIPを持たない）。
#
# SSH鍵は「秘密鍵をTerraformに渡す」のではなく、起動時に反映させたい公開鍵の文字列を
# metadata.ssh_authorized_keys に渡す方式。cloud-initがこれを見て、起動時に
# デフォルトユーザー（イメージ依存。Oracle Linux系なら opc）の ~/.ssh/authorized_keys に書き込む。
# 秘密鍵はローカル/CloudShell側で保管し、Terraformコードやtfvarsには絶対に含めないこと。

resource "oci_core_instance" "vm" {
  compartment_id      = var.compartment_id
  availability_domain = var.availability_domain
  shape                = var.instance_shape
  display_name         = "tyo-test-vm"

  # Flex系シェイプ（例: VM.Standard.E4.Flex）を使う場合、Terraformのスキーマ上はoptionalだが
  # OCI API側は実質必須。固定シェイプ（非Flex）を使う場合はこのブロックは無視される。
  shape_config {
    ocpus         = var.instance_ocpus
    memory_in_gbs = var.instance_memory_in_gbs
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.private.id
    assign_public_ip = false
    display_name     = "tyo-test-vm-vnic"
  }

  source_details {
    source_type = "image"
    source_id   = var.instance_image_id
  }

  metadata = {
    # file()はTerraformを実行しているマシン上でそのパスのファイルを読み込む（~は展開されないので絶対パス必須）
    ssh_authorized_keys = file(var.instance_ssh_public_key_path)
  }
}

########## ルートテーブル（VCN側） ##########
# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_route_table
#
# 構成図の「Route Table」（Destination: 10.2.0.0/16, Target Type: DRG）に対応する。
# 「相手リージョン（Osaka）のVCN宛の通信は、DRGへ転送する」というルール。
# これがないと、サブネット内のVMはDRGの存在を知らず、相手VCNへパケットを送れない。

resource "oci_core_route_table" "private" {
  compartment_id = var.compartment_id
  vcn_id         = oci_core_vcn.this.id
  display_name   = "tyo-test-rt-private"

  route_rules {
    destination       = var.peer_vcn_cidr
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_drg.this.id
  }
}

########## セキュリティリスト（VCN側） ##########
# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_security_list
#
# 構成図の「Security List」の表に1:1で対応する。
# ルートテーブルで「DRGへ転送してよい」と決めても、セキュリティリスト（またはNSG）で許可しない限り
# 実際の通信（ping/SSH等）は通らない。この2つは別々の仕組みである点に注意。

resource "oci_core_security_list" "private" {
  compartment_id = var.compartment_id
  vcn_id         = oci_core_vcn.this.id
  display_name   = "tyo-test-sl-private"

  # 図の Egress: 0.0.0.0/0, All Protocols, All
  # 外向きの通信はすべて許可（戻りの通信もステートフルに許可されるため、これで十分）
  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "all"
  }

  # 図の Ingress: 0.0.0.0/0, ICMP, 3, 4
  # ICMP Type3/Code4（Destination Unreachable: Fragmentation Needed）を許可する定番ルール。
  # Path MTU Discoveryに使われるため、これを塞ぐと一部サイズの通信だけが詰まる、分かりにくい不調の原因になる。
  ingress_security_rules {
    source   = "0.0.0.0/0"
    protocol = "1" # ICMP

    icmp_options {
      type = 3
      code = 4
    }
  }

  # 図の Ingress: 0.0.0.0/0, TCP, 22
  # 検証用にSSH(22番ポート)をどこからでも許可（本番ではソースを絞るべき設定）
  ingress_security_rules {
    source   = "0.0.0.0/0"
    protocol = "6" # TCP

    tcp_options {
      min = 22
      max = 22
    }
  }

  # 図の Ingress: 10.2.0.0/24, All Protocols, All
  # 相手（Osaka）のプライベートサブネットからの通信はすべて許可する、今回の検証の本題にあたるルール
  ingress_security_rules {
    source   = var.peer_subnet_cidr
    protocol = "all"
  }
}

########## DRG ##########
# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_drg
#
# 構成図の「DRG」アイコンに対応する。テナント内のルーティングのハブ本体。

resource "oci_core_drg" "this" {
  compartment_id = var.compartment_id
  display_name   = "tyo-test-drg"
}

# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_drg_attachment
# vcn_id は非推奨。network_details ブロック(type="VCN", id=...)で指定する。
#
# 構成図の「VCNの点線枠とDRGアイコンをつなぐ線」に対応する。VCNをDRGに結びつける。
resource "oci_core_drg_attachment" "vcn" {
  drg_id       = oci_core_drg.this.id
  display_name = "tyo-test-drg-atc-vcn"

  network_details {
    type = "VCN"
    id   = oci_core_vcn.this.id
  }

  drg_route_table_id = oci_core_drg_route_table.vcn_rt.id
}

########## DRGルートテーブル / ルートディストリビューション ##########
# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_drg_route_table
# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_drg_route_distribution
# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_drg_route_distribution_statement
#
# 構成図には描かれていないが、DRGの「内部」の経路制御を担う部分。
# VCN側のルートテーブル（上のoci_core_route_table）は「VMからDRGへ」の経路、
# ここのDRGルートテーブルは「DRGに入った後、どのアタッチメントへ転送するか」を決める、別の階層の設定。

# VCN向け（自テナント内の通信をそのまま通す。VCNアタッチメントは自動でAutogenerated importを持つが、
# 教育用に明示したい場合はこちらでカスタムルートディストリビューションを割り当てる）
resource "oci_core_drg_route_table" "vcn_rt" {
  drg_id          = oci_core_drg.this.id
  display_name    = "tyo-test-drg-vcn_rt"
  is_ecmp_enabled = false

  # ルートテーブルに「どのルートディストリビューションのimportルールを適用するか」を明示する。
  # これを設定しないと vcn_rd を作っても実際には使われない。
  import_drg_route_distribution_id = oci_core_drg_route_distribution.vcn_rd.id
}

resource "oci_core_drg_route_distribution" "vcn_rd" {
  drg_id            = oci_core_drg.this.id
  display_name      = "tyo-test-drg-vcn_rd"
  distribution_type = "IMPORT"
}

resource "oci_core_drg_route_distribution_statement" "vcn_rd_accept_rpc" {
  drg_route_distribution_id = oci_core_drg_route_distribution.vcn_rd.id
  priority                  = 1
  action                    = "ACCEPT"

  match_criteria {
    match_type      = "DRG_ATTACHMENT_TYPE"
    attachment_type = "REMOTE_PEERING_CONNECTION"
  }
}

# VCNアタッチメントの静的ルールは置かない（RPC側から配布されるインポートルール = vcn_rd のみで経路を学習させる方針）。
# 静的ルートを明示的に書きたい場合は oci_core_drg_route_table_route_rule を使う
# （参考: https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_drg_route_table_route_rule ）

# RPC向け（相手VCNのCIDRをここで学習・配布する）
resource "oci_core_drg_route_table" "rpc_rt" {
  drg_id          = oci_core_drg.this.id
  display_name    = "tyo-test-drg-rpc_rt"
  is_ecmp_enabled = false

  import_drg_route_distribution_id = oci_core_drg_route_distribution.rpc_rd.id
}

resource "oci_core_drg_route_distribution" "rpc_rd" {
  drg_id            = oci_core_drg.this.id
  display_name      = "tyo-test-drg-rpc_rd"
  distribution_type = "IMPORT"
}

resource "oci_core_drg_route_distribution_statement" "rpc_rd_accept_vcn" {
  drg_route_distribution_id = oci_core_drg_route_distribution.rpc_rd.id
  priority                  = 1
  action                    = "ACCEPT"

  match_criteria {
    match_type      = "DRG_ATTACHMENT_TYPE"
    attachment_type = "VCN"
  }
}

########## RPC ##########
# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_remote_peering_connection
#
# 構成図の「DRG ⇔ Remote Peering ⇔ DRG」に対応する、Tokyo側のRPCオブジェクト。

# 1段目apply: drg_idのみ指定して作成（peer_id/peer_region_nameはまだ設定しない）
# 2段目apply: 相手のRPC OCIDが分かった時点でpeer_id/peer_region_nameを設定して再apply（peering connect）
resource "oci_core_remote_peering_connection" "this" {
  compartment_id = var.compartment_id
  drg_id         = oci_core_drg.this.id
  display_name   = "tyo-test-rpc"

  peer_id          = var.peer_rpc_id
  peer_region_name = var.peer_region_name
}

# https://registry.terraform.io/providers/oracle/oci/latest/docs/resources/core_drg_attachment_management
# RPC向けDRGアタッチメントは直接作成できないため、作成後にmanagementリソースでルートテーブルを設定する
# （OCI Terraformプロバイダの制約。rkweb本番コードでも同様の2段構成になっている）
resource "oci_core_drg_attachment_management" "rpc" {
  attachment_type = "REMOTE_PEERING_CONNECTION"
  compartment_id  = var.compartment_id
  network_id      = oci_core_remote_peering_connection.this.id
  drg_id          = oci_core_drg.this.id

  display_name       = "tyo-test-drg-atc-rpc"
  drg_route_table_id = oci_core_drg_route_table.rpc_rt.id
}

########## Outputs ##########

output "vcn_id" {
  value = oci_core_vcn.this.id
}

output "subnet_id" {
  value = oci_core_subnet.private.id
}

output "instance_id" {
  value = oci_core_instance.vm.id
}

output "instance_private_ip" {
  value = oci_core_instance.vm.private_ip
}

output "drg_id" {
  value = oci_core_drg.this.id
}

output "rpc_id" {
  value = oci_core_remote_peering_connection.this.id
}

output "rpc_peering_status" {
  value = oci_core_remote_peering_connection.this.peering_status
}

