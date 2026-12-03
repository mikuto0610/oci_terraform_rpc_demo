tenancy_ocid     = "ocid1.tenancy.oc25..xxxxxxxx"
region           = "ap-dcc-tokyo-1"
compartment_id   = "ocid1.compartment.oc25..xxxxxxxx"
vcn_cidr         = "10.1.0.0/16"
subnet_cidr      = "10.1.0.0/24"
peer_vcn_cidr    = "10.2.0.0/16"
peer_subnet_cidr = "10.2.0.0/24"

availability_domain = "wwww:AP-DCC-TOKYO-1-AD-1"
instance_image_id   = "ocid1.image.oc25.ap-dcc-tokyo-1.xxxxxxxx"
# ローカルCLIで実行する場合: ~は展開されないため絶対パスで指定
# Resource Manager(ORM)で実行する場合: ORMのサンドボックスはアップロードした設定一式しか見えないため、
#   .pubファイルをこのtokyo/フォルダに置いた上で、ファイル名のみ（相対パス）を指定する
instance_ssh_public_key_path = "ssh-key-tyo.key.pub"

# 1段目applyではnullのままでよい（RPC作成のみ）
# 2段目applyでOsaka側のピア接続OCIDを記入する
peer_rpc_id = null
