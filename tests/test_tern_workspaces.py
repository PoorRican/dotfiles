import json
import os
from pathlib import Path
import signal
import socket
import subprocess
import sys
import tempfile
import time
import unittest


TOOLS = Path(__file__).resolve().parents[1] / "configs" / "tern-workspaces"
CLI = TOOLS / "tern-workspace.py"
RELAY = TOOLS / "ollama-relay.py"


class WorkspaceOperatorTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="tern-test.")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.log = self.root / "commands"
        self.kubeconfig = self.root / "fixture-kubeconfig"
        self.kubeconfig.touch()
        self.workspace = {}
        for name, port in (("first", 2222), ("second", 2223)):
            key = self.root / f"{name} fixture key"
            pins = self.root / f"{name} known hosts"
            key.write_text("synthetic identity\n")
            pins.write_text("synthetic pin\n")
            self.workspace[name] = {
                "identityFile": str(key), "knownHostsFile": str(pins),
                "kubeContext": f"context-{name}", "kubeconfigFile": str(self.kubeconfig),
                "namespace": f"namespace-{name}", "sshService": f"service-{name}",
                "sshPort": port, "sshHostKeyAlias": f"pin-{name}", "sshUser": "operator",
                "ollama": {
                    "model": f"example:{name}", "upstreamModel": f"example:{name}-context",
                    "upstreamPort": 11434, "remotePort": 11435, "contextWindow": 8192,
                    "maxTokens": 4096,
                },
            }
        self.config = self.root / "workspaces.json"
        self.config.write_text(json.dumps(self.workspace))
        self.env = os.environ | {
            "PATH": f"{self.root}:{os.environ['PATH']}",
            "XDG_RUNTIME_DIR": str(self.root), "WORKSPACE_TEST_LOG": str(self.log),
        }
        self.executable("kubectl", '''
log(["kubectl", *sys.argv[1:]])
print("Forwarding from 127.0.0.1:54321 -> 22", flush=True)
time.sleep(60)
''')
        self.executable("ssh", '''
log(["ssh", *sys.argv[1:], sys.stdin.read()])
raise SystemExit(23)
''')
        self.executable("tern", '''
log(["tern", *sys.argv[1:]])
''')

    def executable(self, name, body):
        path = self.root / name
        path.write_text(f"#!{sys.executable}\n" + '''
import json, os, sys, time

def log(args):
    with open(os.environ["WORKSPACE_TEST_LOG"], "a") as f:
        print(json.dumps(args), file=f)
''' + body)
        path.chmod(0o700)

    def commands(self):
        return [json.loads(line) for line in self.log.read_text().splitlines()]

    def invoke(self, *args, input=""):
        return subprocess.run([sys.executable, str(CLI), str(self.config), *args],
                              env=self.env, input=input, text=True, capture_output=True, timeout=8)

    def test_ssh_selects_workspace_and_preserves_stdin_status_and_identity(self):
        completed = self.invoke("second", "ssh", "--", "fixture-command", "--value", input="stdin")
        self.assertEqual(completed.returncode, 23, completed.stderr)
        kubectl, ssh = self.commands()
        self.assertEqual(kubectl, ["kubectl", "--kubeconfig", str(self.kubeconfig), "--context",
                                  "context-second", "-n", "namespace-second", "port-forward", "--address",
                                  "127.0.0.1", "service/service-second", ":2223"])
        self.assertIn("HostKeyAlias=pin-second", ssh)
        self.assertIn('UserKnownHostsFile="' + self.workspace["second"]["knownHostsFile"] + '"', ssh)
        self.assertIn("StrictHostKeyChecking=yes", ssh)
        self.assertIn("IdentityAgent=none", ssh)
        self.assertEqual(ssh[ssh.index("-i") + 1], self.workspace["second"]["identityFile"])
        self.assertEqual(ssh[-6:], ["-p", "54321", "operator@127.0.0.1", "fixture-command", "--value", "stdin"])
        self.assertEqual(Path(self.workspace["second"]["identityFile"]).read_text(), "synthetic identity\n")
        self.assertEqual(Path(self.workspace["second"]["knownHostsFile"]).read_text(), "synthetic pin\n")
        self.assertEqual(list(self.root.glob("tern-ws.*")), [])

    def test_tern_ssh_transport_is_explicit(self):
        completed = self.invoke("first", "ssh", "--tern", "-t")
        self.assertEqual(completed.returncode, 0, completed.stderr)
        _, tern = self.commands()
        self.assertEqual(tern[:2], ["tern", "ssh"])
        self.assertIn("-t", tern)
        self.assertIn("HostKeyAlias=pin-first", tern)

    def test_model_file_is_workspace_specific_and_never_connects(self):
        completed = self.invoke("second", "model-file")
        self.assertEqual(completed.returncode, 0, completed.stderr)
        self.assertEqual(completed.stdout, "FROM example:second\nPARAMETER num_ctx 8192\n")
        self.assertFalse(self.log.exists())

    def test_missing_pin_does_not_connect_or_generate_state(self):
        pins = Path(self.workspace["first"]["knownHostsFile"])
        pins.unlink()
        completed = self.invoke("first", "ssh")
        self.assertEqual(completed.returncode, 125, completed.stderr)
        self.assertIn("knownHostsFile", completed.stderr)
        self.assertFalse(pins.exists())
        self.assertFalse(self.log.exists())

    def test_forward_only_cleans_up_children_and_socket_on_stop(self):
        self.executable("ssh", '''
log(["ssh", str(os.getpid()), *sys.argv[1:]])
time.sleep(60)
''')
        proc = subprocess.Popen([sys.executable, str(CLI), str(self.config), "first", "ssh", "--ollama", "-N"],
                                env=self.env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        try:
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline and proc.poll() is None:
                if self.log.exists() and len(self.commands()) == 2:
                    break
                time.sleep(0.02)
            _, ssh = self.commands()
            self.assertIn("-N", ssh)
            self.assertIn("ExitOnForwardFailure=yes", ssh)
            loopback, port, path = ssh[ssh.index("-R") + 1].split(":", 2)
            self.assertEqual((loopback, port), ("127.0.0.1", "11435"))
            with socket.socket(socket.AF_UNIX) as client:
                client.connect(path)
                client.sendall(b"GET /api/tags HTTP/1.0\r\n\r\n")
                self.assertIn(b" 405 ", client.makefile("rb").readline())
            proc.send_signal(signal.SIGTERM)
            _, stderr = proc.communicate(timeout=5)
            self.assertEqual(proc.returncode, 143, stderr)
            self.assertFalse(Path(path).exists())
            with self.assertRaises(ProcessLookupError):
                os.kill(int(ssh[1]), 0)
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.communicate(timeout=5)

    def test_relay_rewrites_only_allowed_model(self):
        import runpy

        build = runpy.run_path(str(RELAY))["build"]
        req = {"model": "example:one", "messages": [{"role": "user", "content": "hello"}],
               "api_key": "fixture", "stream": True, "stream_options": {"include_usage": True}}
        self.assertEqual(build(req, "example:one", "example:alias", 100), {
            "model": "example:alias", "messages": [{"role": "user", "content": "hello"}],
            "stream": True, "stream_options": {"include_usage": True}, "max_tokens": 100,
        })
        with self.assertRaisesRegex(ValueError, "only model example:one"):
            build(req | {"model": "example:other"}, "example:one", "example:alias", 100)
        with self.assertRaisesRegex(ValueError, "max_tokens"):
            build(req | {"max_tokens": 101}, "example:one", "example:alias", 100)


if __name__ == "__main__":
    unittest.main()
