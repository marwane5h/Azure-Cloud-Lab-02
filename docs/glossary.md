# Glossary

Simple definitions for the words used in Azure Cloud Lab 02.

| Term | Simple meaning |
|---|---|
| **VNet** (Virtual Network) | My own private network inside Azure. Resources in it can talk to each other. |
| **Subnet** | A smaller range inside a VNet. I used one public subnet and one private subnet. |
| **CIDR** | A way to write an IP range, like `10.0.0.0/16` or `10.0.2.0/24`. The number after the slash shows how big the range is. |
| **Bastion / jump host** | A machine that is the only way in from outside. I connect to it first, then jump to the private server. |
| **ProxyJump** | An SSH option (`-J`) that connects through a jump host automatically, in one command. |
| **NAT Gateway** | A service that lets private machines start outbound connections to the internet, while nobody outside can connect in. |
| **NSG** (Network Security Group) | A firewall with allow and deny rules. It must be associated with a subnet or a network card to do anything. |
| **Least privilege** | Giving only the smallest access that is needed, and nothing more. |
| **Public IP** | An address that is reachable from the internet. Only my bastion has one in this lab. |
| **Private IP** | An address that only works inside the network, like `10.0.1.4` or `10.0.2.4`. |
| **FinOps** | The practice of watching cloud costs and deleting what you no longer need. In this lab it means deleting the resource group. |
