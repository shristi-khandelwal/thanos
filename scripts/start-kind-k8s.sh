
kind create cluster --name us --config  ~/KCD/k8s/kind-config-us.yaml 

kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml

kubectl patch deployment ingress-nginx-controller -n ingress-nginx --type='json' -p='[{"op": "remove", "path": "/spec/template/spec/containers/0/resources"}]'

kind create cluster --name eu --config  ~/KCD/k8s/kind-config-eu.yaml 

kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml

kubectl patch deployment ingress-nginx-controller -n ingress-nginx --type='json' -p='[{"op": "remove", "path": "/spec/template/spec/containers/0/resources"}]'
