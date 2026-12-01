#!/usr/bin/env bash
# WARNING: this script deletes the ENTIRE resource group "rg-lab02-netsec".
# It removes the VNet, subnets, NSGs, VMs, NAT Gateway, and public IPs.
# There is no undo. Use it only after you are sure you want to clean up the lab.

set -euo pipefail

RESOURCE_GROUP="rg-lab02-netsec"

echo "Resource group to delete: ${RESOURCE_GROUP}"
echo "This will delete everything inside it. There is no undo."
read -r -p "Are you sure? Type 'yes' to continue: " answer

if [[ "${answer}" != "yes" ]]; then
    echo "Cancelled. Nothing was deleted."
    exit 0
fi

echo "Deleting ${RESOURCE_GROUP}..."
az group delete --name "${RESOURCE_GROUP}" --yes --no-wait
echo "Delete request sent. The resource group will be removed in the background."
