// tmux-pane-tree のサイドバーへ opencode の稼働状態を通知するプラグイン。
//
// プラグイン同梱の install-agent-hooks.sh が生成するテンプレートを元にしているが、
// フックのパスだけは Nix ストアの絶対パスではなく PATH 上のラッパー名を使う。
// (ストアパスを直書きするとプラグイン更新に追従できず、GC で壊れるため。
//  ラッパーの実体は home.nix の tmux-pane-tree-hooks)
const hook = "tmux_pane_tree_hook_opencode"

export const TmuxSidebarPlugin = async () => {
  return {
    event: async ({ event }) => {
      const eventType = String(event?.type ?? "")
      const status = String(
        event?.properties?.status?.type
        ?? event?.status
        ?? event?.state
        ?? ""
      )
      const message = String(
        event?.properties?.status?.message
        ?? event?.properties?.error?.message
        ?? event?.message
        ?? event?.summary
        ?? event?.transcript_summary
        ?? ""
      )

      if (!eventType && !status && !message) {
        return
      }

      const payload = JSON.stringify({
        event: eventType,
        status,
        message,
      })

      const proc = Bun.spawn([hook, payload], {
        env: {
          ...process.env,
        },
        stdin: "ignore",
        stdout: "ignore",
        stderr: "ignore",
      })

      await proc.exited
    },
  }
}
