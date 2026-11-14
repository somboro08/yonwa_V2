import type { ReactNode } from "react";

function safeHref(value: string): string | null {
  const href = value.trim();
  if (/^(https?:\/\/|mailto:|\/)/i.test(href)) return href;
  return null;
}

function inlineMarkdown(source: string): ReactNode[] {
  const pattern = /(\[[^\]]+\]\((?:https?:\/\/|mailto:|\/)[^\s)]+\)|\*\*[^*]+\*\*|__[^_]+__|~~[^~]+~~|\x60[^\x60]+\x60|\*[^*]+\*|_[^_]+_)/g;
  return source.split(pattern).filter(Boolean).map((part, index) => {
    const link = part.match(/^\[([^\]]+)\]\(([^)]+)\)$/);
    if (link) {
      const href = safeHref(link[2]);
      return href
        ? <a key={index} href={href} target="_blank" rel="noopener noreferrer" className="font-medium underline underline-offset-2 decoration-current/40 hover:decoration-current">{link[1]}</a>
        : link[1];
    }
    if ((part.startsWith("**") && part.endsWith("**")) || (part.startsWith("__") && part.endsWith("__"))) {
      return <strong key={index} className="font-semibold text-inherit">{part.slice(2, -2)}</strong>;
    }
    if (part.charCodeAt(0) === 96 && part.charCodeAt(part.length - 1) === 96) {
      return <code key={index} className="rounded-md bg-black/10 px-1.5 py-0.5 font-mono text-[0.9em]">{part.slice(1, -1)}</code>;
    }
    if (part.startsWith("~~") && part.endsWith("~~")) {
      return <del key={index}>{part.slice(2, -2)}</del>;
    }
    if ((part.startsWith("*") && part.endsWith("*")) || (part.startsWith("_") && part.endsWith("_"))) {
      return <em key={index}>{part.slice(1, -1)}</em>;
    }
    return part;
  });
}

function cells(line: string): string[] {
  return line.trim().replace(/^\|/, "").replace(/\|$/, "")
    .split(/(?<!\\)\|/)
    .map((cell) => cell.replace(/\\\|/g, "|").trim());
}

function isTableSeparator(line: string): boolean {
  return /^\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?$/.test(line.trim());
}

function isBlockStart(lines: string[], index: number): boolean {
  const line = lines[index]?.trim() ?? "";
  return /^(\x60{3,}|~{3,})/.test(line)
    || /^#{1,6}\s+/.test(line)
    || /^[-*+]\s+/.test(line)
    || /^\d+[.)]\s+/.test(line)
    || /^>\s?/.test(line)
    || /^([-*_])\1\1+\s*$/.test(line)
    || (index + 1 < lines.length && line.includes("|") && isTableSeparator(lines[index + 1]));
}

/** Safe Markdown renderer shared by every viewport of Grio. Raw HTML is never interpreted. */
export function ChatMarkdown({ content }: { content: string }) {
  const lines = content.replace(/\r\n?/g, "\n").split("\n");
  const blocks: ReactNode[] = [];
  let index = 0;

  while (index < lines.length) {
    const line = lines[index].trim();
    if (!line) { index += 1; continue; }

    const fence = line.match(/^(\x60{3,}|~{3,})\s*([\w.+-]*)\s*$/);
    if (fence) {
      const marker = fence[1][0];
      const closingFence = new RegExp("^" + marker + "{" + fence[1].length + ",}\\s*$");
      const code: string[] = [];
      index += 1;
      while (index < lines.length && !closingFence.test(lines[index].trim())) {
        code.push(lines[index]);
        index += 1;
      }
      if (index < lines.length) index += 1;
      blocks.push(
        <div key={"code-" + index} className="max-w-full overflow-hidden rounded-xl border border-current/10 bg-black/[0.06]">
          {fence[2] ? <div className="border-b border-current/10 px-3 py-1.5 text-[10px] font-semibold uppercase tracking-wide opacity-60">{fence[2]}</div> : null}
          <pre className="max-w-full overflow-x-auto p-3 text-xs leading-relaxed"><code className="font-mono">{code.join("\n")}</code></pre>
        </div>,
      );
      continue;
    }

    const heading = line.match(/^(#{1,6})\s+(.+)$/);
    if (heading) {
      const className = heading[1].length <= 2 ? "text-base font-semibold leading-snug" : "text-sm font-semibold leading-snug";
      blocks.push(<h3 key={index} className={className}>{inlineMarkdown(heading[2])}</h3>);
      index += 1;
      continue;
    }

    if (/^([-*_])\1\1+\s*$/.test(line)) {
      blocks.push(<hr key={index} className="border-current/15" />);
      index += 1;
      continue;
    }

    if (index + 1 < lines.length && line.includes("|") && isTableSeparator(lines[index + 1])) {
      const headers = cells(line);
      const alignments = cells(lines[index + 1]).map((cell) => cell.startsWith(":") && cell.endsWith(":") ? "center" : cell.endsWith(":") ? "right" : "left");
      index += 2;
      const rows: string[][] = [];
      while (index < lines.length && lines[index].trim().includes("|") && lines[index].trim() !== "") {
        rows.push(cells(lines[index]));
        index += 1;
      }
      blocks.push(
        <div key={"table-" + index} className="max-w-full overflow-x-auto rounded-lg border border-current/10">
          <table className="w-full min-w-max border-collapse text-left text-xs">
            <thead><tr>{headers.map((cell, i) => <th key={i} style={{ textAlign: alignments[i] as "left" | "center" | "right" }} className="border-b border-current/15 bg-black/[0.04] px-3 py-2 font-semibold">{inlineMarkdown(cell)}</th>)}</tr></thead>
            <tbody>{rows.map((row, ri) => <tr key={ri}>{headers.map((_, ci) => <td key={ci} style={{ textAlign: alignments[ci] as "left" | "center" | "right" }} className="border-b border-current/10 px-3 py-2 align-top">{inlineMarkdown(row[ci] ?? "")}</td>)}</tr>)}</tbody>
          </table>
        </div>,
      );
      continue;
    }

    if (/^[-*+]\s+/.test(line)) {
      const items: ReactNode[] = [];
      while (index < lines.length && /^\s*[-*+]\s+/.test(lines[index])) {
        const item = lines[index].replace(/^\s*[-*+]\s+/, "");
        const task = item.match(/^\[([ xX])\]\s+(.*)$/);
        items.push(<li key={index} className="pl-0.5">{task ? <span className="inline-flex items-start gap-2"><input type="checkbox" checked={task[1].toLowerCase() === "x"} readOnly className="mt-1 accent-current" /><span>{inlineMarkdown(task[2])}</span></span> : inlineMarkdown(item)}</li>);
        index += 1;
      }
      blocks.push(<ul key={"list-" + index} className="list-disc space-y-1 pl-5">{items}</ul>);
      continue;
    }

    if (/^\d+[.)]\s+/.test(line)) {
      const items: ReactNode[] = [];
      while (index < lines.length && /^\s*\d+[.)]\s+/.test(lines[index])) {
        items.push(<li key={index}>{inlineMarkdown(lines[index].replace(/^\s*\d+[.)]\s+/, ""))}</li>);
        index += 1;
      }
      blocks.push(<ol key={"ordered-" + index} className="list-decimal space-y-1 pl-5">{items}</ol>);
      continue;
    }

    if (/^>\s?/.test(line)) {
      const quote: string[] = [];
      while (index < lines.length && /^>\s?/.test(lines[index].trim())) {
        quote.push(lines[index].trim().replace(/^>\s?/, ""));
        index += 1;
      }
      blocks.push(<blockquote key={"quote-" + index} className="rounded-r-lg border-l-2 border-primary/70 bg-black/[0.04] px-3 py-2">{quote.map((part, i) => <p key={i}>{inlineMarkdown(part)}</p>)}</blockquote>);
      continue;
    }

    const paragraph: string[] = [line];
    index += 1;
    while (index < lines.length && lines[index].trim() && !isBlockStart(lines, index)) {
      paragraph.push(lines[index].trim());
      index += 1;
    }
    blocks.push(<p key={"paragraph-" + index}>{inlineMarkdown(paragraph.join(" "))}</p>);
  }

  return <div className="min-w-0 max-w-full space-y-3 break-words [overflow-wrap:anywhere]">{blocks}</div>;
}
