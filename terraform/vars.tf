#Set public SSH key
variable "ssh_key" {
  default = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMxQssCSQv0MGPoPdGoahvSy2QOltxxj9fNQTLtLoXzt cameron@DESKTOP-0862IAC"
}

#Establish which Proxmox host to spin a VM up on
    # The node name
variable "proxmox_host" {
    default = "camster"
}
#Specify which template name to use
variable "template_name" {
    default = "ubuntu-2404-template"
}
#Establish which nic to utilize
variable "nic_name" {
    default = "vmbr1"
}

#Provide the url of the host you would like the API to communicate on.
    #It is safe to default to setting this as the URL for what you used
    #as your `proxmox_host`, although they can be different
variable "api_url" {
    default = "https://10.0.0.201:8006/"
}
#Blank var for use by terraform.tfvars
variable "token_secret" {
}
#Blank var for use by terraform.tfvars
variable "token_id" {
}
