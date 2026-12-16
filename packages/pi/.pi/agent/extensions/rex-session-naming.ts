import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export default function rexSessionNaming(pi: ExtensionAPI) {
  if (!process.env.REX_BLOCK) return;

  let startupContext: Promise<string> | undefined;

  pi.on("before_agent_start", async (event) => {
    startupContext ??= pi
      .exec("rex", ["__internal", "session-start", "--agent", "pi"], {
        timeout: 1500,
      })
      .then(({ code, stdout }) => (code === 0 ? stdout.trim() : ""))
      .catch(() => "");

    const context = await startupContext;
    if (context) {
      event.systemPromptOptions.sections.rex_context = context;
    }
  });
}
