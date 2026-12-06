/**
 * Claude Code-style statusline footer.
 *
 * Mirrors ~/.claude/statusline.sh: tokens/context on the left, then model,
 * thinking level, directory, and git branch; session cost sits on the right
 * where CC shows rate limits (OpenRouter has none, so cost takes that slot).
 * Plain text only — no nerd-font glyphs, they rendered badly in Ghostty.
 */

import type {
	ExtensionAPI,
	ReadonlyFooterDataProvider,
	Theme,
	TUI,
} from "@earendil-works/pi-coding-agent";
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";
import { basename } from "node:path";

function fmtTokens(n: number): string {
	if (n >= 1_000_000) {
		const m = n / 1_000_000;
		const rounded = Math.floor(m * 10) / 10;
		return `${Number.isInteger(rounded) ? rounded.toFixed(0) : rounded.toFixed(1)}M`;
	}
	if (n >= 1_000) {
		const k = n / 1_000;
		const rounded = Math.floor(k * 10) / 10;
		return `${Number.isInteger(rounded) ? rounded.toFixed(0) : rounded.toFixed(1)}k`;
	}
	return `${Math.floor(n)}`;
}

type SessionEntry = {
	type: string;
	message?: { role: string; usage?: { cost?: { total?: number } } };
};

function sessionCost(entries: SessionEntry[]): number {
	let cost = 0;
	for (const e of entries) {
		if (e.type === "message" && e.message?.role === "assistant") {
			cost += e.message.usage?.cost?.total ?? 0;
		}
	}
	return cost;
}

export default function (pi: ExtensionAPI) {
	pi.on("session_start", (_event, ctx) => {
		if (ctx?.hasUI === false) return;

		ctx.ui.setFooter(
			(_tui: TUI, theme: Theme, footerData: ReadonlyFooterDataProvider) => {
				const unsub = footerData.onBranchChange(() => _tui.requestRender());

				return {
					dispose: unsub,
					invalidate() {},
					render(width: number): string[] {
						const parts: string[] = [];

						const usage = ctx.getContextUsage();
						const window =
							usage?.contextWindow ?? ctx.model?.contextWindow ?? null;
						if (window != null) {
							const tokens = usage?.tokens;
							const used = tokens == null ? "[--]" : fmtTokens(tokens);
							const pct =
								usage?.percent == null || usage.percent <= 0
									? "[--]"
									: `[${Math.floor(usage.percent)}%]`;
							parts.push(`${used}/${fmtTokens(window)}`, pct);
						}

						const model = ctx.model;
						if (model) {
							// Catalog names are vendor-prefixed ("DeepSeek: DeepSeek V4 Flash");
							// the statusline shows the bare model name.
							parts.push((model.displayName || model.name || model.id).replace(/^[^:]+:\s+/, ""));
							const effort = ctx.thinkingLevel;
							if (effort) parts.push(`(${effort})`);
						}

						parts.push(`\uF07B ${basename(ctx.cwd)}`);
						const branch = footerData.getGitBranch();
						if (branch) parts.push(`\uE0A0 ${branch}`);

						const left = theme.fg("muted", parts.join(" "));
						const cost = sessionCost(ctx.sessionManager.getBranch() as SessionEntry[]);
						const right = theme.fg("dim", `$${cost.toFixed(2)}`);
						const pad = " ".repeat(
							Math.max(1, width - visibleWidth(left) - visibleWidth(right)),
						);
						return [truncateToWidth(left + pad + right, width)];
					},
				};
			},
		);
	});
}
