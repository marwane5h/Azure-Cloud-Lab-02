# Lessons learned

Short, honest notes from Azure Cloud Lab 02. I am still learning, so these are things I noticed while building, not rules for everyone.

## What went well

- **I planned the network before creating resources.** Writing the VNet and subnet ranges first made the NSG and NAT steps much easier to think about.
- **The backend never had a public IP.** That made the isolation simple to see: if there is no public address, there is no direct way in.
- **The SSH jump worked on the first real try.** Using `ProxyJump` (`-J`) let me reach the private server through the bastion without opening a port on the backend.
- **The NAT proof was clear.** Seeing the backend's outbound IP equal the NAT Gateway IP showed that traffic really goes out through the NAT.
- **Clean-up was one command.** Deleting the resource group removed everything at once.

## What was hard

- **Remembering to associate the NSG with the subnet.** At first it is easy to create a rule and forget that an unassociated NSG does nothing.
- **Choosing the right source range.** I had to be careful to use `<MY_PUBLIC_IP>` for the bastion and `10.0.1.0/24` for the backend, not "Any".
- **Understanding the extra reserved IPs.** I expected 256 addresses in a /24, but Azure keeps 5 for itself, so only 251 are available.
- **Keeping the two zones apart in my head.** The public subnet and the private subnet look similar in the portal, so reading the names carefully matters.
- **Trusting the host key.** I used `StrictHostKeyChecking=no` for speed, and I noted that in real use I would keep host key checking on.

## What I would do differently next time

- Take short notes right after each step, not at the end.
- Check the NSG association in the portal before testing SSH.
- Use an SSH config file (`examples/ssh-config.example`) from the start, so the jump command is shorter.
- Delete unused resources during the lab instead of only at the end.
