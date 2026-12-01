# Commands cheatsheet

All commands from Azure Cloud Lab 02, each with a one-line explanation. Replace the placeholders `rg-lab02-netsec`, `<MY_PUBLIC_IP>`, and the names if you reuse them in another lab.

> [!NOTE]
> The lab values (VNet name, subnet names, VM names, NSG names) are fixed in this repo so the notes match the screenshots.

## Resource group

```bash
az group create --name rg-lab02-netsec --location belgiumcentral
```
Create the resource group that holds all lab resources.

## Virtual network and subnets

```bash
az network vnet create \
  --resource-group rg-lab02-netsec \
  --name vnet-lab02-core \
  --address-prefixes 10.0.0.0/16
```
Create the VNet with the address space `10.0.0.0/16`.

```bash
az network vnet subnet create \
  --resource-group rg-lab02-netsec \
  --vnet-name vnet-lab02-core \
  --name snet-public-bastion \
  --address-prefixes 10.0.1.0/24
```
Create the public subnet for the bastion.

```bash
az network vnet subnet create \
  --resource-group rg-lab02-netsec \
  --vnet-name vnet-lab02-core \
  --name snet-private-backend \
  --address-prefixes 10.0.2.0/24
```
Create the private subnet for the backend.

## NSGs and rules

```bash
az network nsg create --resource-group rg-lab02-netsec --name nsg-public-bastion
```
Create the public NSG.

```bash
az network nsg create --resource-group rg-lab02-netsec --name nsg-private-backend
```
Create the private NSG.

```bash
az network nsg rule create \
  --resource-group rg-lab02-netsec \
  --nsg-name nsg-public-bastion \
  --name Allow-SSH-From-MyIP \
  --priority 100 \
  --protocol Tcp \
  --destination-port-ranges 22 \
  --source-address-prefixes <MY_PUBLIC_IP> \
  --destination-address-prefixes 10.0.1.0/24 \
  --access Allow
```
Allow SSH (22/TCP) to the bastion only from my public IP.

```bash
az network nsg rule create \
  --resource-group rg-lab02-netsec \
  --nsg-name nsg-private-backend \
  --name Allow-SSH-From-Bastion \
  --priority 100 \
  --protocol Tcp \
  --destination-port-ranges 22 \
  --source-address-prefixes 10.0.1.0/24 \
  --destination-address-prefixes 10.0.2.0/24 \
  --access Allow
```
Allow SSH (22/TCP) to the backend only from the bastion subnet.

## Associate NSGs with subnets

```bash
az network vnet subnet update \
  --resource-group rg-lab02-netsec \
  --vnet-name vnet-lab02-core \
  --name snet-public-bastion \
  --network-security-group nsg-public-bastion
```
Attach the public NSG to the public subnet.

```bash
az network vnet subnet update \
  --resource-group rg-lab02-netsec \
  --vnet-name vnet-lab02-core \
  --name snet-private-backend \
  --network-security-group nsg-private-backend
```
Attach the private NSG to the private subnet.

## Virtual machines

```bash
az vm create \
  --resource-group rg-lab02-netsec \
  --name vm-bastion \
  --image Ubuntu2204 \
  --size Standard_B2ats_v2 \
  --admin-username azureuser \
  --ssh-key-values ~/.ssh/id_ed25519.pub \
  --vnet-name vnet-lab02-core \
  --subnet snet-public-bastion \
  --public-ip-sku Standard
```
Create the bastion VM with a public IP.

```bash
az vm create \
  --resource-group rg-lab02-netsec \
  --name vm-backend \
  --image Ubuntu2204 \
  --size Standard_B2ats_v2 \
  --admin-username azureuser \
  --ssh-key-values ~/.ssh/id_ed25519.pub \
  --vnet-name vnet-lab02-core \
  --subnet snet-private-backend \
  --public-ip-address ""
```
Create the backend VM with **no** public IP.

## NAT Gateway

```bash
az network public-ip create \
  --resource-group rg-lab02-netsec \
  --name pip-nat-lab02 \
  --sku Standard
```
Create the public IP for the NAT Gateway.

```bash
az network nat gateway create \
  --resource-group rg-lab02-netsec \
  --name nat-lab02-private \
  --public-ip-addresses pip-nat-lab02
```
Create the NAT Gateway and attach its public IP.

```bash
az network vnet subnet update \
  --resource-group rg-lab02-netsec \
  --vnet-name vnet-lab02-core \
  --name snet-private-backend \
  --nat-gateway nat-lab02-private
```
Attach the NAT Gateway to the private subnet only.

## Proof and clean-up

```bash
BASTION_IP=$(az vm show -d -g rg-lab02-netsec -n vm-bastion --query publicIps -o tsv)
NAT_IP=$(az network public-ip show -g rg-lab02-netsec -n pip-nat-lab02 --query ipAddress -o tsv)
```
Read the bastion public IP and the NAT Gateway public IP into variables.

```bash
ssh -o StrictHostKeyChecking=no -J azureuser@$BASTION_IP azureuser@10.0.2.4 \
    "hostname && hostname -I && curl -s ifconfig.me; echo ''"
```
Jump through the bastion to the backend and print its name, its private IP, and the public IP it uses.

```bash
az group delete --name rg-lab02-netsec --yes --no-wait
```
Delete the whole resource group so nothing keeps costing money.
