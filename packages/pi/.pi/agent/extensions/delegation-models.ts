import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export default function delegationModels(pi: ExtensionAPI) {
  if (process.env.PI_SUBAGENT_CHILD === "1") return;

  pi.on("before_agent_start", ({ systemPromptOptions }, ctx) => {
    const { sections, selectedTools } = systemPromptOptions;
    if (!selectedTools.includes("subagent") || !ctx.model) return;

    // An empty scope means the entire catalogue, not a useful shortlist.
    const provider = ctx.model.provider;
    const scoped = new Set(
      ctx.scopedModels.filter(({ model }) => model.provider === provider).map(({ model }) => model.id),
    );
    if (!scoped.size) return;

    const models = ctx.modelRegistry.getAvailable()
      .filter((model) => model.provider === provider && scoped.has(model.id))
      .map((model) => `${provider}/${model.id}`);
    if (models.length) sections.delegation_models = models.join("\n");
  });
}
