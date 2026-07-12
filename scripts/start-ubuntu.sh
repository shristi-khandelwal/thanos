
brew install --cask multipass

multipass launch --name k3s-node --memory 8G --disk 30G --cpus 3

multipass mount ~/KCD k3s-node:~/KCD

multipass shell k3s-node