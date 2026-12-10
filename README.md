# 配布用コード（記事「【OCI】誰でも簡単！Terraformで一からリージョン間RPCを構築してみた」第1回対応）

記事の「①スタックの作成」で示したTerraformコードそのものです。`tokyo/`・`osaka/`それぞれをOCI Resource Managerのスタック（または`terraform` CLI）で使ってください。

## 構成
```
tokyo/
├── main.tf           # VCN・サブネット・インスタンス・ルートテーブル・セキュリティリスト・DRG・RPC等を定義
├── variables.tf       # 入力変数の定義
└── terraform.tfvars   # 実際に入れる値（OCID等はダミー値。ご自身の環境の値に書き換えてください）
osaka/
└── （tokyoと同じ構成。display_nameの接頭辞がtokyo→osaka、CIDR/リージョンが入れ替わっているだけ）
```

## 使う前に準備するもの
- SSH鍵ペア（検証用に新規作成することを推奨）
  ```bash
  ssh-keygen -t rsa -N "" -f ./ssh-key-tokyo.key   # tokyo用
  ssh-keygen -t rsa -N "" -f ./ssh-key-osaka.key   # osaka用
  ```
  できた`ssh-key-tyo.key.pub`・`ssh-key-uky.key.pub`を、それぞれ`tokyo/`・`osaka/`フォルダ直下に置いてください（`terraform.tfvars`の`instance_ssh_public_key_path`がこのファイル名を相対パスで参照しています）。**秘密鍵（拡張子なしの方）は絶対にこのフォルダに置かない・Terraformに渡さないこと。**
- `terraform.tfvars`内の`xxxxxxxx`/`yyyyyyyy`になっている箇所を、実際の検証環境のOCID等に置き換える

## 実行順序
1. `tokyo/`・`osaka/`それぞれで1段目apply（`peer_rpc_id`はnullのまま）
2. OCIコンソールで両者のRPCを「接続の確立」（手動connect。Terraformのapplyでは行わない）
3. 接続後のRPC詳細画面の「ピア接続OCID」を、相手側の`terraform.tfvars`の`peer_rpc_id`に設定して2段目apply

詳細な手順・ハマりどころは記事本文を参照してください。
