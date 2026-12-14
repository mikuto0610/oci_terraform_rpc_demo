tenancy_ocid     = "ocid1.tenancy.xxxxxxxx"
region           = "xxxx"
compartment_id   = "ocid1.compartment.xxxxxxxx"
vcn_cidr         = "10.1.0.0/16"
subnet_cidr      = "10.1.0.0/24"
peer_vcn_cidr    = "10.2.0.0/16"
peer_subnet_cidr = "10.2.0.0/24"

availability_domain = "xxxx:yyyy"
instance_image_id   = "ocid1.image.xxxxxxxx"
# Resource Manager(ORM)で実行する場合: ORMのサンドボックスはアップロードした設定一式しか見えないため、
#   .pubファイルをこのtokyo/フォルダに置いた上で、ファイル名のみ（相対パス）を指定する
instance_ssh_public_key_path = "ssh-key-tokyo.key.pub"

# 大阪側の output rpc_id / region を設定する
peer_rpc_id      = "ocid1.remotepeeringconnection.xxxx"
peer_region_name = "＜大阪リージョンのリージョン識別子＞"
