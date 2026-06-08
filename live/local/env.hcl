# Inputs shared across every unit in the `local` environment.
inputs = {
  cluster_name = "platform-local"
  node_image   = "kindest/node:v1.31.4"

  # localtest.me resolves *.localtest.me -> 127.0.0.1 with no /etc/hosts edits.
  base_domain = "localtest.me"
}
