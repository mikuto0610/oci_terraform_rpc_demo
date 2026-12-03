variable "tenancy_ocid" {
  description = "Tokyo側のテナンシーOCID"
  type        = string
}

variable "region" {
  description = "Tokyo側のリージョン（例: ap-dcc-tokyo-1）"
  type        = string
}

variable "compartment_id" {
  description = "VCN/DRG/RPCを作成するコンパートメントOCID"
  type        = string
}

variable "vcn_cidr" {
  description = "Tokyo側に作るVCNのCIDR（例: 10.1.0.0/16）"
  type        = string
}

variable "subnet_cidr" {
  description = "Tokyo側VCN内に作るプライベートサブネットのCIDR（例: 10.1.0.0/24）"
  type        = string
}

variable "peer_vcn_cidr" {
  description = "Osaka側VCNのCIDR全体。DRGルートテーブルの宛先として使う（例: 10.2.0.0/16）"
  type        = string
}

variable "peer_subnet_cidr" {
  description = "Osaka側プライベートサブネットのCIDR。セキュリティリストの許可対象として使う（例: 10.2.0.0/24）"
  type        = string
}

# ---- インスタンス用の変数 ----

variable "availability_domain" {
  description = "インスタンスを配置するAD名"
  type        = string
}

variable "instance_shape" {
  description = "インスタンスのシェイプ"
  type        = string
  default     = "VM.Standard.E4.Flex"
}

variable "instance_ocpus" {
  description = "Flexシェイプ使用時のOCPU数"
  type        = number
  default     = 1
}

variable "instance_memory_in_gbs" {
  description = "Flexシェイプ使用時のメモリ(GB)"
  type        = number
  default     = 8
}

variable "instance_image_id" {
  description = "起動に使うイメージのOCID"
  type        = string
}

variable "instance_ssh_public_key_path" {
  description = "インスタンスに登録するSSH公開鍵(.pub)のファイルパス。ローカルCLI実行なら絶対パス（~は展開されない）で指定できるが、Resource Manager(ORM)経由の場合はサンドボックス環境からアップロードした設定一式しか見えないため、main.tfと同じフォルダに.pubを置いた上で相対パス（ファイル名のみ）を指定すること"
  type        = string
}

# ---- 2段目apply（peering connect）で使う変数。1段目applyの時点ではnullのままで良い ----

variable "peer_rpc_id" {
  description = "Osaka側RPCのOCID。1段目applyで相手が作成した後に設定する"
  type        = string
  default     = null
}

variable "peer_region_name" {
  description = "Osaka側のリージョン名"
  type        = string
  default     = null
}
