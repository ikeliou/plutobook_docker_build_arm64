sudo docker build --target builder -t debug-builder .
sudo docker run --rm -it debug-builder /bin/bash