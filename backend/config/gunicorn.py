"""How gunicorn answers the requests on the live server: `gunicorn -c python:config.gunicorn config.wsgi`."""

# Inside the container; nothing outside of it can reach the port.
bind = "0.0.0.0:8000"
workers = 2
threads = 4
timeout = 30
# Each process is replaced now and then, so that a slow leak never becomes a problem; not all of them at once.
max_requests = 2000
max_requests_jitter = 200
# The heartbeat is a file, and the disk of a busy server can be slow.
worker_tmp_dir = "/dev/shm"  # noqa: S108
control_socket_disable = True
# No log of the requests: it would hold the addresses of the readers.
