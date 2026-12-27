import contextlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import yaml

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "modules/generative-ai"))
from registry import StartupError, compile_config, parse_allowed_hosts


class RegistryTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)

    def write(self, name, **data):
        path = self.root / f"{name}.inference.yaml"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(yaml.safe_dump(data))

    def test_cli_requires_valid_api_key_credential(self):
        keys = self.root / "keys"
        peers = self.root / "peers.json"
        peers.write_text("{}")
        command = [sys.executable, str(Path(sys.modules["registry"].__file__)),
                   str(self.root), "/bin/gufo", "/bin/crucible", str(peers), str(keys), ""]
        for invalid in (None, b"", b"short\n", b"${env.KEY}" + b"a" * 32, b"\xff"):
            with self.subTest(invalid=invalid):
                if invalid is not None:
                    keys.write_bytes(invalid)
                result = subprocess.run(command, capture_output=True)
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(result.stdout, b"")
        expected = ["sk-" + "a" * 32, "sk-" + "b" * 32]
        keys.write_text("\n".join(expected) + "\n")
        result = subprocess.run(command, capture_output=True, check=True)
        self.assertEqual(json.loads(result.stdout)["apiKeys"], expected)

    def test_sdcpp_descriptors_register_only_on_the_shared_peer(self):
        self.write("custom/model", id="custom", backend="sdcpp", requiredFiles={"weights.gguf": 3})
        (self.root / "custom/weights.gguf").write_bytes(b"abc")
        self.write("incomplete", id="incomplete", backend="sdcpp", requiredFiles={"missing.gguf": 3})
        self.write("redirect", id="redirect", backend="sdcpp", proxy="http://example.org")
        peers = {"sdcpp": {"proxy": "http://127.0.0.1:4001/sdcpp/v1", "models": []}}
        with contextlib.redirect_stderr(io.StringIO()):
            config = compile_config(self.root, "/bin/gufo", peers)
        self.assertEqual(config["peers"]["sdcpp"]["models"], ["custom"])
        self.assertEqual(config["models"], {})
        self.assertEqual(peers["sdcpp"]["models"], [])

    def test_relative_and_external_weights(self):
        external = self.root / "external.gguf"
        external.touch()
        self.write("nested/local", id="Local model", type="llm", model="shard.gguf", draft=str(external), group="text")
        (self.root / "nested/shard.gguf").touch()
        self.write("external", id="External", type="llm", model=str(external), group="text")
        models = compile_config(self.root, "/bin/gufo")["models"]
        self.assertEqual(set(models), {"Local model", "External"})
        self.assertIn(f"--model {self.root}/nested/shard.gguf", models["Local model"]["cmd"])
        self.assertIn(f"--dflash-model {external}", models["Local model"]["cmd"])

    def test_mtp_sidecar_enables_mtp_decoding(self):
        (self.root / "weights.gguf").touch()
        (self.root / "mtp.gguf").touch()
        self.write("mtp", id="MTP model", type="llm", model="weights.gguf", mtp="mtp.gguf", group="text")
        model = compile_config(self.root, "/bin/gufo")["models"]["MTP model"]
        self.assertIn(f"--speculative mtp --mtp-model {self.root}/mtp.gguf", model["cmd"])
        self.assertNotIn("--dflash-model", model["cmd"])

    def test_mtp_can_reference_a_combined_model(self):
        (self.root / "weights.gguf").touch()
        self.write("combined", id="Combined", type="llm", model="weights.gguf", mtp="weights.gguf", group="text")
        model = compile_config(self.root, "/bin/gufo")["models"]["Combined"]
        self.assertIn(f"--speculative mtp --mtp-model {self.root}/weights.gguf", model["cmd"])

    def test_draft_and_mtp_are_mutually_exclusive(self):
        (self.root / "weights.gguf").touch()
        (self.root / "draft.gguf").touch()
        (self.root / "mtp.gguf").touch()
        self.write("invalid", id="Invalid", type="llm", model="weights.gguf",
                   draft="draft.gguf", mtp="mtp.gguf", group="text")
        with contextlib.redirect_stderr(io.StringIO()) as log:
            models = compile_config(self.root, "/bin/gufo")["models"]
        self.assertEqual(models, {})
        self.assertIn("draft and mtp are mutually exclusive", log.getvalue())

    def test_mmproj_declares_image_input(self):
        (self.root / "weights.gguf").touch()
        (self.root / "mmproj.gguf").touch()
        self.write("vision", id="Vision", type="llm", model="weights.gguf", mmproj="mmproj.gguf", group="text")
        self.write("plain", id="Plain", type="llm", model="weights.gguf", group="text")
        models = compile_config(self.root, "/bin/gufo")["models"]
        self.assertIn(f"--mmproj {self.root}/mmproj.gguf", models["Vision"]["cmd"])
        self.assertEqual(models["Vision"]["capabilities"], {"in": ["text", "image"], "out": ["text"]})
        self.assertNotIn("capabilities", models["Plain"])

    def test_image_model_declares_image_output(self):
        self.write("img", id="Image model", type="image", model=".", group="image")
        models = compile_config(self.root, "/bin/gufo")["models"]
        self.assertEqual(models["Image model"]["capabilities"], {"in": ["text", "image"], "out": ["image"]})

    def test_speech_peers_require_installed_model_files(self):
        self.write("whisper/model", id="Systran/faster-whisper-small", backend="speaches",
                   requiredFiles={"cache/snapshots/rev/model.bin": 3})
        self.write("tts/model", id="qwen3-tts", backend="tts", requiredFiles={"weights.gguf": 3})
        self.write("tts/invalid", id="tts/../model", backend="tts")
        peers = {"speaches": {"proxy": "http://127.0.0.1:4004", "models": []},
                 "tts": {"proxy": "http://127.0.0.1:4002", "models": []}}
        (self.root / "tts/weights.gguf").write_bytes(b"abc")
        with contextlib.redirect_stderr(io.StringIO()):
            config = compile_config(self.root, "/bin/gufo", peers)
        self.assertEqual(set(config["peers"]), {"tts"})
        self.assertEqual(config["peers"]["tts"]["models"], ["qwen3-tts"])
        snapshot = self.root / "whisper/cache/snapshots/rev"
        snapshot.mkdir(parents=True)
        (snapshot / "model.bin").write_bytes(b"abc")
        with contextlib.redirect_stderr(io.StringIO()) as log:
            config = compile_config(self.root, "/bin/gufo", peers)
        self.assertIn("invalid peer model ID", log.getvalue())
        self.assertEqual(config["peers"]["speaches"]["models"], ["Systran/faster-whisper-small"])
        self.assertEqual(config["captureBuffer"], 0)

    def test_bad_descriptors_do_not_hide_valid_models(self):
        (self.root / "weights.gguf").touch()
        self.write("a", id="model", type="llm", model="weights.gguf", group="text")
        self.write("b", id="model", type="llm", model="weights.gguf", group="text")
        self.write("c", id="broken", type="llm", model="weights.gguf", group="text", requiredFiles={"weights.gguf": 2})
        self.write("d", id="forbidden", type="llm", model="weights.gguf", group="text", cmd="unexpected")
        self.write("e", id="incomplete", type="llm", model="missing.gguf", group="text")
        with contextlib.redirect_stderr(io.StringIO()) as log:
            models = compile_config(self.root, "/bin/gufo")["models"]
        self.assertEqual(set(models), {"model"})
        for reason in ("duplicate model ID", "unexpected file size", "unknown descriptor field", "missing or unreadable"):
            self.assertIn(reason, log.getvalue())

    def test_missing_group_aborts_startup(self):
        (self.root / "weights.gguf").touch()
        self.write("ungrouped", id="Ungrouped", type="llm", model="weights.gguf")
        with self.assertRaises(StartupError) as context:
            compile_config(self.root, "/bin/gufo")
        self.assertIn("'Ungrouped' must declare a non-empty group", str(context.exception))

        keys = self.root / "keys"
        peers = self.root / "peers.json"
        keys.write_text("sk-" + "a" * 32 + "\n")
        peers.write_text("{}")
        command = [sys.executable, str(Path(sys.modules["registry"].__file__)),
                   str(self.root), "/bin/gufo", "/bin/crucible", str(peers), str(keys), ""]
        result = subprocess.run(command, capture_output=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        self.assertIn(b"must declare a non-empty group", result.stderr)

    def test_warm_qwen(self):
        qwen4, qwen38, image = "Qwen4-35B-A3B", "Qwen3.8 Flash Next", "qwen-image-2.1"
        (self.root / "weights.gguf").touch()
        self.assertNotIn("hooks", compile_config(self.root, "/bin/gufo"))
        (self.root / "a.inference.json").write_text(json.dumps({"id": "legacy", "type": "llm", "model": "weights.gguf"}))
        (self.root / "a.inference.yaml").write_text(
            f"id: {qwen4}\ntype: llm\nmodel: weights.gguf\ngroup: text\npreload: true\n"
        )
        self.write("b", id=qwen38, type="llm", model="weights.gguf", group="text")
        self.write("c", id=image, type="image", model=".", group="image", ttl=120)
        config = compile_config(self.root, "/bin/gufo")
        self.assertEqual(config["hooks"]["on_startup"]["preload"], [qwen4])
        groups = config["routing"]["router"]["settings"]["groups"]
        self.assertEqual(groups["text"], {"swap": True, "exclusive": False, "members": [qwen4, qwen38]})
        self.assertEqual(groups["image"]["members"], [image])
        self.assertFalse(groups["image"]["exclusive"])
        self.assertEqual(config["models"][image]["ttl"], 120)
        self.assertNotIn("ttl", config["models"][qwen38])
        self.assertNotIn("ttl", config["models"][qwen4])
        self.assertNotIn("legacy", config["models"])

    def test_crucible_pack_descriptor_auto_detects_settings(self):
        pack = self.root / "crucible/Qwen3.8-Flash-Next-exl3-4.05bpw_h6_ng6"
        pack.mkdir(parents=True)
        (pack / "config.json").write_text(json.dumps({
            "text_config": {"max_position_embeddings": 262144},
            "vision_config": {"hidden_size": 1152},
        }))
        self.write(
            "crucible/Qwen3.8-Flash-Next-exl3-4.05bpw_h6_ng6/model",
            id="Qwen3.8 Flash Next Crucible",
            type="crucible",
            group="text",
        )
        config = compile_config(self.root, "/bin/gufo", crucible="/bin/crucible")
        self.assertEqual(set(config["models"]), {"Qwen3.8 Flash Next Crucible"})
        model = config["models"]["Qwen3.8 Flash Next Crucible"]
        self.assertIn(f"/bin/crucible serve {pack}", model["cmd"])
        self.assertIn('--model-id "Qwen3.8 Flash Next Crucible"', model["cmd"])
        self.assertIn("--port ${PORT}", model["cmd"])
        self.assertIn("--streams 4", model["cmd"])
        self.assertIn("--ctx 262144", model["cmd"])
        self.assertIn("--state-dir /var/cache/crucible", model["cmd"])
        self.assertIn("--state-disk-gib 200", model["cmd"])
        self.assertIn("--default-thinking on", model["cmd"])
        self.assertIn("CRUCIBLE_TWIN=1", model["env"])
        self.assertIn("HOME=/var/lib/gufo", model["env"])
        self.assertEqual(model["checkEndpoint"], "/health")
        self.assertEqual(model["capabilities"], {
            "in": ["text", "image"],
            "out": ["text"],
            "context": 262144,
            "tools": True,
            "reasoning": True,
        })
        self.assertNotIn("useModelName", model)

    def test_crucible_allowed_hosts_reach_the_engine(self):
        pack = self.root / "crucible/host-pack"
        pack.mkdir(parents=True)
        (pack / "config.json").write_text(json.dumps({"max_position_embeddings": 262144}))
        self.write("crucible/host-pack/model", id="Host Crucible", type="crucible", group="text")
        cmd = compile_config(
            self.root,
            "/bin/gufo",
            crucible="/bin/crucible",
            allowed_hosts=["bosgamem5", "bosgamem5.lan"],
        )["models"]["Host Crucible"]["cmd"]
        self.assertIn("--allowed-host bosgamem5", cmd)
        self.assertIn("--allowed-host bosgamem5.lan", cmd)

    def test_crucible_without_allowed_hosts_adds_no_flag(self):
        pack = self.root / "crucible/plain-pack"
        pack.mkdir(parents=True)
        (pack / "config.json").write_text(json.dumps({"max_position_embeddings": 262144}))
        self.write("crucible/plain-pack/model", id="Plain Crucible", type="crucible", group="text")
        cmd = compile_config(self.root, "/bin/gufo", crucible="/bin/crucible")["models"]["Plain Crucible"]["cmd"]
        self.assertNotIn("--allowed-host", cmd)

    def test_parse_allowed_hosts(self):
        self.assertEqual(parse_allowed_hosts(""), [])
        self.assertEqual(parse_allowed_hosts("a.b, c "), ["a.b", "c"])
        # Crucible accepts IPv6 literals in brackets and HOST:PORT entries.
        self.assertEqual(
            parse_allowed_hosts("[::1] , 127.0.0.1 , host:8080"),
            ["[::1]", "127.0.0.1", "host:8080"],
        )
        for invalid in ("bad host", "a;b", "${env.X}", "-o"):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                parse_allowed_hosts(invalid)

    def test_crucible_descriptor_overrides_and_text_only(self):
        pack = self.root / "crucible/text-pack"
        pack.mkdir(parents=True)
        (pack / "config.json").write_text("{not json")
        with contextlib.redirect_stderr(io.StringIO()) as log:
            self.write("crucible/text-pack/model", id="Broken Crucible", type="crucible", group="text")
            self.assertEqual(compile_config(self.root, "/bin/gufo", crucible="/bin/crucible")["models"], {})
        self.assertIn("invalid config.json", log.getvalue())
        (pack / "config.json").write_text(json.dumps({"max_position_embeddings": 8192}))
        self.write(
            "crucible/text-pack/model",
            id="Text Crucible",
            type="crucible",
            group="text",
            sessions=2,
            think=False,
            vision=False,
        )
        models = compile_config(self.root, "/bin/gufo", crucible="/bin/crucible")["models"]
        model = models["Text Crucible"]
        self.assertIn("--streams 2", model["cmd"])
        self.assertIn("--ctx 8192", model["cmd"])
        self.assertIn("--default-thinking off", model["cmd"])
        self.assertIn("--no-vision", model["cmd"])
        self.assertEqual(model["capabilities"]["in"], ["text"])
        self.assertEqual(model["capabilities"]["context"], 8192)

    def test_crucible_context_detection_and_yarn(self):
        pack = self.root / "crucible/long-pack"
        pack.mkdir(parents=True)
        (pack / "config.json").write_text(json.dumps({"max_position_embeddings": 524288}))
        self.write("crucible/long-pack/model", id="Long Crucible", type="crucible", group="text")
        model = compile_config(self.root, "/bin/gufo", crucible="/bin/crucible")["models"]["Long Crucible"]
        self.assertIn("--ctx 524288", model["cmd"])
        self.assertNotIn("--state-dir", model["cmd"])
        self.assertEqual(model["capabilities"]["context"], 524288)
        self.write(
            "crucible/long-pack/model",
            id="Long Crucible",
            type="crucible",
            group="text",
            context=262144,
        )
        model = compile_config(self.root, "/bin/gufo", crucible="/bin/crucible")["models"]["Long Crucible"]
        self.assertIn("--ctx 262144", model["cmd"])
        self.assertIn("--state-dir", model["cmd"])

    def test_crucible_missing_group_aborts_startup(self):
        pack = self.root / "crucible/ungrouped-pack"
        pack.mkdir(parents=True)
        (pack / "config.json").write_text(json.dumps({"max_position_embeddings": 262144}))
        self.write("crucible/ungrouped-pack/model", id="Ungrouped Crucible", type="crucible")
        with self.assertRaises(StartupError) as context:
            compile_config(self.root, "/bin/gufo", crucible="/bin/crucible")
        self.assertIn("'Ungrouped Crucible' must declare a non-empty group", str(context.exception))

    def test_only_nix_config_can_register_peers(self):
        self.write("image/model", id="Image model", type="image", model=".", group="image")
        self.write("video/model", id="example-video", type="peer", peer="video", port=4001, basePath="/sdcpp/v1")
        peers = {"video": {"proxy": "http://127.0.0.1:4001/sdcpp/v1", "models": ["trusted-video"]}}
        self.write("collision", id="trusted-video", type="image", model=".", group="image")
        with contextlib.redirect_stderr(io.StringIO()) as log:
            config = compile_config(self.root, "/bin/gufo", peers)
        self.assertIn("unsupported model type", log.getvalue())
        self.assertIn("duplicate model ID", log.getvalue())
        self.assertIn('--served-model-name "Image model"', config["models"]["Image model"]["cmd"])
        self.assertEqual(set(config["models"]), {"Image model"})
        self.assertEqual(config["peers"], peers)


if __name__ == "__main__":
    unittest.main()
