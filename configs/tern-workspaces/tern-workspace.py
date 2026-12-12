"""Operator commands for named remote workspaces; native Tern state stays unmanaged."""

import argparse
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import tempfile
import time


RELAY = Path(__file__).with_name("ollama-relay.py")
PORT_LINE = re.compile(r"^Forwarding from 127\.0\.0\.1:(\d+) ")
READY_TIMEOUT = 30


class WorkspaceError(Exception):
    pass


def kubectl_args(workspace):
    args = ["kubectl"]
    if workspace["kubeconfigFile"] is not None:
        args += ["--kubeconfig", workspace["kubeconfigFile"]]
    if workspace["kubeContext"] is not None:
        args += ["--context", workspace["kubeContext"]]
    return args + ["-n", workspace["namespace"], "port-forward", "--address", "127.0.0.1",
                   f"service/{workspace['sshService']}", f":{workspace['sshPort']}"]


def ssh_args(workspace, args, port, relay):
    pins = workspace["knownHostsFile"]
    if any(char.isspace() for char in pins):
        pins = f'"{pins}"'
    command = (["tern", "ssh"] if args.tern else ["ssh"]) + [
        "-F", "/dev/null", "-i", workspace["identityFile"],
        "-o", "IdentitiesOnly=yes", "-o", "IdentityAgent=none", "-o", "BatchMode=yes",
        "-o", "ForwardAgent=no", "-o", "ServerAliveInterval=30",
        "-o", f"HostKeyAlias={workspace['sshHostKeyAlias']}", "-o", "StrictHostKeyChecking=yes",
        "-o", "HostKeyAlgorithms=ssh-ed25519", "-o", "CheckHostIP=no",
        "-o", f"UserKnownHostsFile={pins}", "-o", "GlobalKnownHostsFile=/dev/null",
    ]
    if not args.tern:
        command += ["-o", "UpdateHostKeys=no"]
    if args.tty:
        command += ["-t"]
    if args.forward_only:
        command += ["-N"]
    if relay is not None:
        command += ["-o", "ExitOnForwardFailure=yes", "-R",
                    f"127.0.0.1:{workspace['ollama']['remotePort']}:{relay}"]
    return command + ["-p", port, f"{workspace['sshUser']}@127.0.0.1", *args.command]


def stop_children(children):
    for child in reversed(children):
        if child.poll() is None:
            child.terminate()
    for child in reversed(children):
        try:
            child.wait(timeout=2)
        except subprocess.TimeoutExpired:
            child.kill()
            child.wait()


def run_ssh(workspace, args):
    for key in ("identityFile", "knownHostsFile"):
        if not Path(workspace[key]).is_file():
            raise WorkspaceError(f"{key} must point to an existing file: {workspace[key]}")

    stop_signal = 0

    def on_signal(number, _frame):
        nonlocal stop_signal
        stop_signal = number

    def wait_for(ready, *required):
        deadline = time.monotonic() + READY_TIMEOUT
        while not stop_signal and time.monotonic() < deadline:
            if any(child.poll() is not None for child in required):
                break
            result = ready()
            if result:
                return result
            time.sleep(0.1)
        return None

    for sig in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(sig, on_signal)

    runtime_dir = os.environ.get("XDG_RUNTIME_DIR") or None
    with tempfile.TemporaryDirectory(prefix="tern-ws.", dir=runtime_dir) as temp:
        runtime = Path(temp)
        logfile = runtime / "port-forward.log"
        children = []
        try:
            with logfile.open("w") as log:
                forwarding = subprocess.Popen(kubectl_args(workspace), stdin=subprocess.DEVNULL,
                                              stdout=log, stderr=subprocess.STDOUT)
            children.append(forwarding)
            with logfile.open() as log:
                def read_port():
                    for line in log:
                        if match := PORT_LINE.match(line):
                            return match[1]

                port = wait_for(read_port, forwarding)
            if stop_signal:
                return 128 + stop_signal
            if port is None:
                detail = logfile.read_text(errors="replace").strip()
                raise WorkspaceError("kubectl port-forward did not become ready" + (f":\n{detail}" if detail else ""))

            relay_path = None
            if args.ollama:
                config = workspace["ollama"]
                relay_path = runtime / "relay.sock"
                relay = subprocess.Popen([
                    sys.executable, "-I", str(RELAY), str(relay_path), "--model", config["model"],
                    "--upstream-model", config["upstreamModel"], "--upstream-port", str(config["upstreamPort"]),
                    "--max-tokens", str(config["maxTokens"]),
                ], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
                children.append(relay)
                ready = wait_for(relay_path.is_socket, *children)
                if stop_signal:
                    return 128 + stop_signal
                if not ready:
                    raise WorkspaceError("inference relay did not become ready")

            # Inherit standard input and the controlling terminal rather than asking kubectl to allocate a PTY.
            ssh = subprocess.Popen(ssh_args(workspace, args, port, relay_path))
            children.append(ssh)
            while not stop_signal:
                status = ssh.poll()
                if status is not None:
                    return status if status >= 0 else 128 - status
                if forwarding.poll() is not None:
                    raise WorkspaceError("kubectl port-forward stopped")
                if relay_path is not None and relay.poll() is not None:
                    raise WorkspaceError("inference relay stopped")
                time.sleep(0.1)
            return 128 + stop_signal
        finally:
            stop_children(children)


def main(config_path, argv):
    parser = argparse.ArgumentParser(prog="tern-workspace", description=__doc__)
    parser.add_argument("workspace", help="workspace name declared in Home Manager")
    subcommands = parser.add_subparsers(dest="action", required=True)
    ssh = subcommands.add_parser("ssh", help="open a pinned shell or an inference tunnel through Kubernetes")
    ssh.add_argument("--ollama", action="store_true", help="forward the configured inference-only relay")
    ssh.add_argument("--tern", action="store_true", help="use 'tern ssh' instead of OpenSSH (not native Tern enrollment)")
    tty = ssh.add_mutually_exclusive_group()
    tty.add_argument("-t", "--tty", action="store_true", help="force a PTY")
    tty.add_argument("-N", dest="forward_only", action="store_true", help="forward only, without a remote shell")
    ssh.add_argument("command", nargs=argparse.REMAINDER, help="remote shell command, optionally preceded by --")
    subcommands.add_parser("model-file", help="print the Ollama context template without installing a model")
    args = parser.parse_args(argv)
    with open(config_path) as config:
        workspaces = json.load(config)
    if args.workspace not in workspaces:
        parser.error(f"unknown workspace {args.workspace!r}; configured: {', '.join(sorted(workspaces)) or '(none)'}")
    workspace = workspaces[args.workspace]
    ollama = workspace["ollama"]
    if args.action == "model-file" or args.ollama:
        if ollama is None:
            parser.error(f"workspace {args.workspace!r} has no Ollama configuration")
    if args.action == "model-file":
        print(f"FROM {ollama['model']}\nPARAMETER num_ctx {ollama['contextWindow']}")
        return 0
    if args.command[:1] == ["--"]:
        args.command = args.command[1:]
    if args.forward_only and args.command:
        ssh.error("-N does not accept a remote command")
    try:
        return run_ssh(workspace, args)
    except (OSError, WorkspaceError) as exc:
        print(f"tern-workspace: {exc}", file=sys.stderr)
        return 125


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2:]))
