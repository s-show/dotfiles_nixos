#!/usr/bin/env node
// tmux 上で動く AI エージェント（Pi, Claude Code）の稼働状態を集約し、
// tmux のペイン user option (@agent_status) へ反映する常駐デーモン。
//
// - Pi: herdr の Pi integration (herdr-agent-state.ts) が話す Unix socket プロトコルを
//   そのまま受信する (HERDR_ENV / HERDR_SOCKET_PATH / HERDR_PANE_ID 経由)。
// - Claude Code: hooks では状態を正確に判定できない (herdr 自身もこの理由で撤退した) ため、
//   capture-pane を定期的にスキャンするヒューリスティックで代替する。

"use strict";

const net = require("net");
const fs = require("fs");
const os = require("os");
const { execFileSync } = require("child_process");

const SOCKET_PATH =
  process.env.HERDR_SOCKET_PATH || `/tmp/tmux-agent-state-${os.userInfo().username}.sock`;
const POLL_INTERVAL_MS = 2000;
const CAPTURE_LINES = 8;

function tmux(args) {
  try {
    return execFileSync("tmux", args, { encoding: "utf8" });
  } catch {
    return "";
  }
}

function setAgentStatus(paneId, state) {
  if (!paneId || !state) return;
  try {
    execFileSync("tmux", ["set-option", "-p", "-t", paneId, "@agent_status", state]);
  } catch {
    // pane may already be gone; ignore
  }
}

function setAgentKind(paneId, agent) {
  if (!paneId || !agent) return;
  try {
    execFileSync("tmux", ["set-option", "-p", "-t", paneId, "@agent_kind", agent]);
  } catch {
    // pane may already be gone; ignore
  }
}

function refreshAllClients() {
  const clients = tmux(["list-clients", "-F", "#{client_name}"])
    .split("\n")
    .map((s) => s.trim())
    .filter(Boolean);
  for (const client of clients) {
    try {
      execFileSync("tmux", ["refresh-client", "-S", "-t", client]);
    } catch {
      // client may have detached between list and refresh; ignore
    }
  }
}

// ---- Pi 向け: herdr-agent-state.ts のソケットプロトコルを受信するサーバー ----

function handlePiRequest(request) {
  if (!request || typeof request !== "object") return;
  const { method, params } = request;
  if (method === "pane.report_agent" && params && params.pane_id && params.state) {
    setAgentStatus(params.pane_id, params.state);
    setAgentKind(params.pane_id, params.agent);
    refreshAllClients();
  }
  // pane.report_agent_session は herdr 独自のセッション再開機能向けなので無視する
}

function startSocketServer() {
  try {
    fs.unlinkSync(SOCKET_PATH);
  } catch {
    // ソケットファイルが存在しなければ何もしない
  }

  const server = net.createServer((socket) => {
    let buffer = "";
    socket.on("data", (chunk) => {
      buffer += chunk.toString("utf8");
      let newlineIndex;
      while ((newlineIndex = buffer.indexOf("\n")) !== -1) {
        const line = buffer.slice(0, newlineIndex);
        buffer = buffer.slice(newlineIndex + 1);
        if (line.trim()) {
          try {
            handlePiRequest(JSON.parse(line));
          } catch {
            // 不正なJSONは無視
          }
        }
      }
      // Pi 側は data イベントの発火だけを ACK として見ているので中身は問わない
      socket.write('{"ok":true}\n');
    });
    socket.on("error", () => {});
  });

  server.on("error", (err) => {
    console.error(`[agent_state_daemon] socket server error: ${err.message}`);
  });

  server.listen(SOCKET_PATH, () => {
    console.log(`[agent_state_daemon] listening on ${SOCKET_PATH}`);
  });

  const cleanup = () => {
    try {
      fs.unlinkSync(SOCKET_PATH);
    } catch {
      // ignore
    }
    process.exit(0);
  };
  process.on("SIGINT", cleanup);
  process.on("SIGTERM", cleanup);
}

// ---- Claude Code 向け: capture-pane ヒューリスティックスキャナー ----

const SPINNER_RE = /[⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏]/;
const WORKING_RE = /esc to interrupt/i;
const BLOCKED_RE = /(do you want to|❯\s*1\.|allow this (tool|action))/i;

function classifyClaudePane(text) {
  if (BLOCKED_RE.test(text)) return "blocked";
  if (SPINNER_RE.test(text) || WORKING_RE.test(text)) return "working";
  return "idle";
}

const lastClaudeStatus = new Map();

function pollClaudePanes() {
  const lines = tmux(["list-panes", "-a", "-F", "#{pane_id}\t#{@agent_kind}"])
    .split("\n")
    .filter(Boolean);

  const activePaneIds = new Set();

  for (const line of lines) {
    const [paneId, agentKind] = line.split("\t");
    if (agentKind !== "claude") continue;
    activePaneIds.add(paneId);

    const captured = tmux(["capture-pane", "-p", "-t", paneId, "-S", `-${CAPTURE_LINES}`]);
    const state = classifyClaudePane(captured);

    if (lastClaudeStatus.get(paneId) !== state) {
      lastClaudeStatus.set(paneId, state);
      setAgentStatus(paneId, state);
      refreshAllClients();
    }
  }

  for (const paneId of lastClaudeStatus.keys()) {
    if (!activePaneIds.has(paneId)) {
      lastClaudeStatus.delete(paneId);
    }
  }
}

startSocketServer();
setInterval(pollClaudePanes, POLL_INTERVAL_MS);
