# Acme Corp Minecraft Server — Automated Deployment

> *Day 1. The Minecraft server is down, get it working properly.*

---

## Background

### The situation

My predecessor did a lot of their tasks manually, but they did a decent job of documenting their work.

The problem: they never configured a proper shutdown. Their service file had no `ExecStop`, which meant that when `systemd` stopped the service, it sent `SIGTERM` directly to the JVM. Minecraft does not guarantee a world save flush on `SIGTERM`.

### The fix

Rather than recreate the manual setup, I am automating the entire thing from scratch using Infrastructure as Code. This means:

- Any future sysadmin can redeploy the server in a single command.
- The configuration lives in version control.
- The shutdown problem is fixed properly: the new `systemd` service uses `screen` to keep a console attached to the server process and sends the `stop` command on shutdown before `systemd` is allowed to kill anything.

### How it works

- **Terraform** provisions the AWS infrastructure: an EC2 instance and a security group with the correct inbound rules.
- **Ansible** configures the server: installs Java 25, downloads the Minecraft JAR, accepts the EULA, and registers the `systemd` service.
- **`scripts/deploy.sh`** ties both stages together. It runs Terraform, waits for the instance to become SSH-accessible, generates the Ansible inventory from Terraform's output, and kicks off the playbook.

---

## Requirements

### Tools

The following must be installed on the machine running the deployment:
> **Windows users:** All commands must be run from a WSL Ubuntu terminal. Git Bash and PowerShell are not supported. See [Installing WSL](https://learn.microsoft.com/en-us/windows/wsl/install).

| Tool | Version | Install |
|------|---------|---------|
| Terraform | ≥ 1.6 | [Linux install via apt](https://developer.hashicorp.com/terraform/install#linux) |
| Ansible | ≥ 2.15 | `pip3 install ansible` then `echo 'export PATH=$PATH:~/.local/bin' >> ~/.bashrc && source ~/.bashrc` |
| AWS CLI | ≥ 2.x | [Linux install docs](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) |
| nmap | any | `sudo apt install nmap` |

### AWS Credentials

Pull your temporary credentials from the **AWS Academy Learner Lab** and export them before running anything:

```bash
export AWS_ACCESS_KEY_ID=...
export AWS_SECRET_ACCESS_KEY=...
export AWS_SESSION_TOKEN=...
```

Terraform picks these up automatically, so no credential configuration is needed in the scripts themselves.

### EC2 Key Pair

You need an existing EC2 key pair in your AWS account and the matching `.pem` file on your local machine. Since WSL cannot set proper permissions on files stored on the Windows filesystem, copy the key into your WSL home directory first:

```bash
cp /mnt/c/Users/<yourname>/Downloads/minecraft-key.pem ~/minecraft-key.pem
chmod 400 ~/minecraft-key.pem
```

### Minecraft Server JAR URL

The JAR download URL is version-specific and changes with each Minecraft release. Before running the pipeline, open [`ansible/vars.yml`](ansible/vars.yml) and replace the placeholder with the current link from the [official Minecraft server download page](https://www.minecraft.net/en-us/download/server):

```yaml
minecraft_jar_url: "https://piston-data.mojang.com/v1/objects/<hash>/server.jar"
```

> Always download directly from [minecraft.net](https://www.minecraft.net/en-us/download/server). Third-party mirrors are not verified by Mojang.

---

## Commands

### 1. Clone the repository

```bash
git clone <repo-url>
cd Course-Project-Part-2
```

### 2. Export environment variables

```bash
# AWS credentials from the Learner Lab
export AWS_ACCESS_KEY_ID=...
export AWS_SECRET_ACCESS_KEY=...
export AWS_SESSION_TOKEN=...

# EC2 key pair
export KEY_PAIR_NAME=minecraft-key
export KEY_PATH=~/minecraft-key.pem
```

### 3. Set the Minecraft JAR URL

Edit `ansible/vars.yml` and fill in `minecraft_jar_url` with the download link from [minecraft.net](https://www.minecraft.net/en-us/download/server).

### 4. Deploy

```bash
bash scripts/deploy.sh
```

The script will:
1. Run `terraform init` and `terraform apply` — provisions the EC2 instance and security group, no console required.
2. Poll SSH until the instance is ready (usually 30–60 seconds after the instance enters the `running` state).
3. Write `ansible/inventory.ini` using the public IP from Terraform's output.
4. Run `ansible-playbook` to fully configure the server.

When it finishes, the script prints the server's public IP and the `nmap` verification command.

### 5. Verify the server is running

```bash
nmap -sV -Pn -p T:25565 <public_ip>
```

A healthy server returns:

```
PORT      STATE SERVICE   VERSION
25565/tcp open  minecraft Minecraft 26.1.2
```

### 6. Tear down

When the instance is no longer needed, destroy all AWS resources with:

```bash
bash scripts/teardown.sh
```

This runs `terraform destroy` and removes the EC2 instance and security group cleanly.

---

## Connecting to the Server

### Minecraft client

In Minecraft Java Edition, go to **Multiplayer → Add Server** and enter the public IP as the server address. Port `25565` is the default and does not need to be appended.

> **Note:** EC2 public IPs change on every stop/start cycle. For a stable address, attach an [Elastic IP](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/elastic-ip-addresses-eip.html) to the instance — something worth doing if employees are saving the address in their clients.

---

## Repository Structure

```
Course-Project-Part-2/
├── README.md
├── .gitignore
├── terraform/
│   ├── main.tf          # EC2 instance + security group
│   ├── variables.tf     # Region, instance type, key pair name, SSH CIDR
│   └── outputs.tf       # Public IP
├── ansible/
│   ├── playbook.yml     # All configuration tasks
│   ├── vars.yml         # Minecraft JAR URL, port, heap size — edit before running
│   └── templates/
│       ├── minecraft.service.j2   # systemd unit with graceful ExecStop
│       └── server.properties.j2  # Minecraft server configuration
└── scripts/
    ├── deploy.sh        # End-to-end orchestration (run this)
    └── teardown.sh      # Destroy all AWS resources
```

---

## Resources

- [Minecraft Server Download — minecraft.net](https://www.minecraft.net/en-us/download/server)
- [Terraform AWS Provider Documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Ansible `apt` Module](https://docs.ansible.com/ansible/latest/collections/ansible/builtin/apt_module.html)
- [Adoptium OpenJDK Builds](https://adoptium.net/)
- [systemd Service Unit — freedesktop.org](https://www.freedesktop.org/software/systemd/man/systemd.service.html)
- [nmap Reference Guide](https://nmap.org/book/man.html)
- [AWS EC2 Elastic IP Addresses](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/elastic-ip-addresses-eip.html)