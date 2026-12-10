#!/data/data/com.termux/files/usr/bin/bash
termux-wake-lock
env OLLAMA_HOST=0.0.0.0:11434 ollama serve > ~/ollama.log 2>&1 &
