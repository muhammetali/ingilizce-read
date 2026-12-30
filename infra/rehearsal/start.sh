#!/bin/sh
# What a server starts by itself when it is switched on.
set -eu
# A Docker inside of a Docker may only limit its containers when nothing runs at the top of its cgroups.
mkdir -p /sys/fs/cgroup/init
xargs -rn1 </sys/fs/cgroup/cgroup.procs >/sys/fs/cgroup/init/cgroup.procs || true
sed 's/ / +/g; s/^/+/' /sys/fs/cgroup/cgroup.controllers >/sys/fs/cgroup/cgroup.subtree_control
rm -f /var/run/docker.pid /run/docker/containerd/containerd.pid
/usr/sbin/sshd
nginx
exec dockerd --registry-mirror http://registry:5000 --insecure-registry registry:5000
