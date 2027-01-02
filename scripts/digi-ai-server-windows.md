# DigiAI server: Windows PC setup

Sets up the Windows gaming PC (RTX 3070) to run the AI model for DigiAI (`digi-ai`) on the Linux laptop. Done by hand; `apply.sh` does not run this file.

This repo is public: don't write the PC's or laptop's Tailscale address in here.

## 1. Install with Chocolatey

In PowerShell opened with **Run as administrator**, from your own Windows account (Ollama installs into the account that runs this):

```powershell
choco install ollama -y
choco install tailscale -y      # skip if Tailscale is already installed
```

Close that window. Do everything below in a **normal** PowerShell window.

## 2. Check the graphics card and Tailscale

```powershell
nvidia-smi
tailscale status --self --peers=false
```

Expect: the RTX 3070 in the first, this PC in the second. If it says `Logged out`, run `tailscale up` and sign in.

## 3. Keep Ollama local

Quit Ollama from its tray icon, then:

```powershell
[Environment]::SetEnvironmentVariable("OLLAMA_HOST", "127.0.0.1:11434", "User")
[Environment]::SetEnvironmentVariable("OLLAMA_NO_CLOUD", "1", "User")
[Environment]::SetEnvironmentVariable("OLLAMA_CONTEXT_LENGTH", "65536", "User")
```

These mean: only this PC can reach Ollama, no cloud models, and enough context for Hermes, the program inside DigiAI (it needs at least 64,000).

Start Ollama from the Start menu and open a **new** PowerShell window:

```powershell
Get-Content "$env:LOCALAPPDATA\Ollama\server.log" -Tail 100 | Select-String "cloud disabled"
```

Expect: `Ollama cloud disabled: true`.

## 4. Download and test the model

```powershell
ollama pull qwen3.5:4b
ollama run qwen3.5:4b "Reply with only READY"
ollama ps
```

Expect: `READY`, possibly after some "thinking" text. `ollama ps` should show a context of `65536` and `100% GPU`.

If it shows a CPU share, it still works but slower. To use less graphics memory, run this, then quit Ollama, start it from the Start menu and test again in a new window:

```powershell
[Environment]::SetEnvironmentVariable("OLLAMA_KV_CACHE_TYPE", "q8_0", "User")
```

## 5. Is the model good enough?

```powershell
ollama run qwen3.5:4b
```

Give it an Aurora problem you have already solved, with a few lines of real output. Type `/bye` to leave.

**Stop here if the answers are poor.** Choose another model before going further: see "Switch to another model" in [digi-ai.md](../docs/features/digi-ai.md).

## 6. Limit who can connect

Do this **before** step 7: Ollama has no login, so anyone who can reach it can use it and delete its models.

In the [Tailscale policy editor](https://login.tailscale.com/admin/acls), add this to the `grants` list, with the real addresses (`tailscale ip -4` on each machine):

```json
{
  "src": ["<laptop address>"],
  "dst": ["<PC address>"],
  "ip": ["tcp:11434"]
}
```

Rules add up, so this does nothing while a broader rule, such as the default allow-all, still lets other devices in. Narrow that rule too, keeping the access other devices need.

## 7. Share it with the laptop

```powershell
tailscale serve status
tailscale serve --bg --tcp=11434 tcp://127.0.0.1:11434
tailscale serve status
```

The first line should show nothing already using port 11434. If asked, enable **Serve**, not Funnel (Funnel is public).

Check from the laptop; it should list `qwen3.5:4b`:

```bash
curl --noproxy '*' -fsS --max-time 10 "http://<PC address>:11434/v1/models"
```

Run the same command from another device on the network: it must **fail**. If it works, turn sharing off (below) and fix step 6.

## Day to day

The PC must be awake with Ollama running for the laptop to get answers.

```powershell
ollama stop qwen3.5:4b                  # free graphics memory before gaming
tailscale serve --tcp=11434 off         # stop sharing; step 7 turns it back on
choco upgrade ollama tailscale -y       # update (administrator window)
```
