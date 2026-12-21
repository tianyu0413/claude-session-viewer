'use strict';

// ---------- 小工具 ----------
const $ = (id) => document.getElementById(id);
const ESC = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ESC[c]);

function el(tag, attrs = {}, ...children) {
  const node = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (v == null || v === false) continue;
    if (k === 'class') node.className = v;
    else if (k === 'html') node.innerHTML = v; // 只用于 md() 的输出，md() 会先转义全部输入
    else if (k.startsWith('on')) node.addEventListener(k.slice(2), v);
    else node.setAttribute(k, v);
  }
  for (const c of children.flat()) {
    if (c == null || c === false) continue;
    node.append(c instanceof Node ? c : document.createTextNode(String(c)));
  }
  return node;
}

function storage(key, value) {
  try {
    if (value === undefined) return localStorage.getItem(key);
    localStorage.setItem(key, value);
  } catch (_) { /* 无痕模式等情况下忽略 */ }
  return null;
}

function relTime(iso) {
  if (!iso) return '';
  const d = new Date(iso);
  const diff = (Date.now() - d) / 1000;
  if (diff < 60) return '刚刚';
  if (diff < 3600) return `${Math.floor(diff / 60)} 分钟前`;
  if (diff < 86400) return `${Math.floor(diff / 3600)} 小时前`;
  if (diff < 86400 * 7) return `${Math.floor(diff / 86400)} 天前`;
  return d.toLocaleDateString('zh-CN', { year: 'numeric', month: 'short', day: 'numeric' });
}

const fullTime = (iso) => (iso ? new Date(iso).toLocaleString('zh-CN', { hour12: false }) : '');
const baseName = (p) => (p || '').replace(/\/+$/, '').split('/').pop() || p;

// ---------- Markdown（先转义，再加有限的标签） ----------
// 当前正在渲染的回复所在的工作目录，用来把相对路径链接拼成绝对路径
let linkBase = '';

// 解析 Claude Code 常写的文件链接：相对路径、绝对路径，可带 :行号 或 #L行号
function resolveFileTarget(target) {
  let t = target;
  try { t = decodeURI(t); } catch (_) { /* 保留原样 */ }
  let line = '';
  const m = t.match(/^(.*?)(?::(\d+(?:[-:]\d+)?)|#L(\d+(?:-L?\d+)?))$/);
  if (m && m[1]) { t = m[1]; line = (m[2] || m[3]).replace(/L/g, ''); }
  if (t.startsWith('/') || t.startsWith('~') || /^[A-Za-z]:[\\/]/.test(t) || !linkBase) return { abs: t, line };
  const parts = linkBase.replace(/\/+$/, '').split('/');
  for (const seg of t.split('/')) {
    if (seg === '..') { if (parts.length > 1) parts.pop(); } else if (seg && seg !== '.') parts.push(seg);
  }
  return { abs: parts.join('/') || '/', line };
}

// javascript:、mailto: 等带协议的地址不当作文件；"viewer.py:42" 这种冒号后只有行号的仍是文件
const isSchemeLink = (t) => /^[a-z][a-z0-9+.-]*:(?!\d+(?:[-:]\d+)?$)/i.test(t) && !/^[a-z]:[\\/]/i.test(t);

function inline(src) {
  const slots = [];
  const hold = (html) => `\u0000${slots.push(html) - 1}\u0000`;
  let s = src.replace(/`([^`\n]+)`/g, (_, c) => hold(`<code>${esc(c)}</code>`));
  s = s.replace(/\[([^\]\n]+)\]\(([^\s)]+)\)/g, (whole, text, target) => {
    if (/^https?:\/\//i.test(target)) {
      return hold(`<a href="${esc(target)}" target="_blank" rel="noopener noreferrer">${esc(text)}</a>`);
    }
    if (target.startsWith('#') || isSchemeLink(target)) return whole;
    const { abs, line } = resolveFileTarget(target);
    const full = line ? `${abs}:${line}` : abs;
    return hold(`<span class="file-link" role="button" tabindex="0" data-path="${esc(abs)}" ` +
      `title="${esc(full)}（点击复制路径）">${esc(text)}</span>`);
  });
  s = esc(s);
  s = s.replace(/(^|[\s(（：:])(https?:\/\/[^\s<)）]+)/g,
    (_, pre, u) => `${pre}<a href="${u}" target="_blank" rel="noopener noreferrer">${u}</a>`);
  s = s.replace(/\*\*([^*\n]+?)\*\*/g, '<strong>$1</strong>');
  s = s.replace(/(^|[^*\w])\*(?!\s)([^*\n]+?)\*(?!\*)/g, '$1<em>$2</em>');
  s = s.replace(/~~([^~\n]+)~~/g, '<del>$1</del>');
  // 链接文字里可能还有行内代码的占位符，所以要反复替换到没有为止
  while (/\u0000\d+\u0000/.test(s)) s = s.replace(/\u0000(\d+)\u0000/g, (_, i) => slots[i]);
  return s;
}

const LIST_RE = /^(\s*)([-*+]|\d+[.)])\s+(.*)$/;
const FENCE_RE = /^\s*(`{3,}|~{3,})\s*([\w+#.-]*)/;
const indentOf = (l) => l.match(/^\s*/)[0].replace(/\t/g, '    ').length;

function codeBlock(code, lang) {
  const label = lang || Highlight.resolve('', code) || '代码';
  return `<div class="code"><div class="code-head"><span>${esc(label)}</span>` +
    `<button class="copy" type="button">复制</button></div><pre><code>${Highlight.toHtml(code, lang)}</code></pre></div>`;
}

function readFence(lines, i) {
  const [, fence, lang] = lines[i].match(FENCE_RE);
  const indent = indentOf(lines[i]);
  const buf = [];
  i++;
  while (i < lines.length && !lines[i].trim().startsWith(fence)) {
    buf.push(lines[i].slice(Math.min(indent, indentOf(lines[i]))));
    i++;
  }
  return [codeBlock(buf.join('\n'), lang), i + 1];
}

function parseList(lines, i) {
  const base = indentOf(lines[i]);
  const ordered = /^\s*\d/.test(lines[i]);
  const start = ordered ? parseInt(lines[i], 10) : 1;
  const items = [];
  while (i < lines.length) {
    const l = lines[i];
    if (!l.trim()) {
      const next = lines[i + 1];
      if (next !== undefined && next.trim() && indentOf(next) >= base && (LIST_RE.test(next) || indentOf(next) > base)) { i++; continue; }
      break;
    }
    const ind = indentOf(l);
    const m = l.match(LIST_RE);
    if (m && ind === base) { items.push({ text: [m[3]], extra: [] }); i++; continue; }
    if (ind > base && items.length) {
      const item = items[items.length - 1];
      if (m) { const [h, ni] = parseList(lines, i); item.extra.push(h); i = ni; continue; }
      if (FENCE_RE.test(l)) { const [h, ni] = readFence(lines, i); item.extra.push(h); i = ni; continue; }
      (item.extra.length ? item.extra : item.text).push(item.extra.length ? `<p>${inline(l.trim())}</p>` : l.trim());
      i++;
      continue;
    }
    break;
  }
  const tag = ordered ? 'ol' : 'ul';
  const body = items.map((it) => `<li>${it.text.map(inline).join('<br>')}${it.extra.join('')}</li>`).join('');
  return [`<${tag}${ordered && start !== 1 ? ` start="${start}"` : ''}>${body}</${tag}>`, i];
}

const cells = (row) => row.trim().replace(/^\|/, '').replace(/\|$/, '').split('|').map((c) => c.trim());
const isBlockStart = (l, next) => FENCE_RE.test(l) || /^#{1,6}\s/.test(l) || /^\s*>/.test(l) || LIST_RE.test(l) ||
  /^\s*([-*_])(\s*\1){2,}\s*$/.test(l) || (/^\s*\|/.test(l) && next !== undefined && /^\s*\|?\s*:?-{2,}/.test(next));

function md(src) {
  const lines = String(src ?? '').replace(/\r\n?/g, '\n').split('\n');
  const out = [];
  let i = 0;
  while (i < lines.length) {
    const l = lines[i];
    if (!l.trim()) { i++; continue; }
    if (FENCE_RE.test(l)) { const [h, ni] = readFence(lines, i); out.push(h); i = ni; continue; }
    const h = l.match(/^(#{1,6})\s+(.*)$/);
    if (h) { out.push(`<h${h[1].length}>${inline(h[2])}</h${h[1].length}>`); i++; continue; }
    if (/^\s*([-*_])(\s*\1){2,}\s*$/.test(l)) { out.push('<hr>'); i++; continue; }
    if (/^\s*>/.test(l)) {
      const buf = [];
      while (i < lines.length && /^\s*>/.test(lines[i])) buf.push(lines[i++].replace(/^\s*>\s?/, ''));
      out.push(`<blockquote>${md(buf.join('\n'))}</blockquote>`);
      continue;
    }
    if (/^\s*\|/.test(l) && i + 1 < lines.length && /^\s*\|?\s*:?-{2,}/.test(lines[i + 1])) {
      const head = cells(l);
      i += 2;
      const rows = [];
      while (i < lines.length && /^\s*\|/.test(lines[i])) rows.push(cells(lines[i++]));
      out.push(`<table><thead><tr>${head.map((c) => `<th>${inline(c)}</th>`).join('')}</tr></thead><tbody>` +
        rows.map((r) => `<tr>${head.map((_, k) => `<td>${inline(r[k] ?? '')}</td>`).join('')}</tr>`).join('') +
        '</tbody></table>');
      continue;
    }
    if (LIST_RE.test(l)) { const [h2, ni] = parseList(lines, i); out.push(h2); i = ni; continue; }
    const buf = [];
    while (i < lines.length && lines[i].trim() && !(buf.length && isBlockStart(lines[i], lines[i + 1]))) buf.push(lines[i++]);
    out.push(`<p>${buf.map(inline).join('<br>')}</p>`);
  }
  return out.join('');
}

// ---------- 工具调用的摘要 ----------
function toolLabel(name, input = {}) {
  const short = name.startsWith('mcp__') ? name.split('__').slice(2).join('__') || name : name;
  const pick = input.description || input.command || input.file_path || input.path || input.query ||
    input.url || input.pattern || input.prompt || input.skill || input.title || '';
  return { name: short, detail: String(pick).split('\n')[0].slice(0, 120) };
}

const LIMIT = 4000;
// lang 为空时按纯文本显示；有值时用 Highlight 着色（它会先转义全部文本）
function longText(text, cls, lang) {
  const pre = el('pre', { class: cls });
  const fill = (s) => { if (lang) pre.innerHTML = Highlight.toHtml(s, lang); else pre.textContent = s; };
  if (text.length <= LIMIT) { fill(text); return pre; }
  fill(text.slice(0, LIMIT));
  const more = el('button', { class: 'more', type: 'button' }, `显示全部（共 ${text.length.toLocaleString()} 字符）`);
  more.addEventListener('click', () => { fill(text); more.remove(); });
  return el('div', {}, pre, more);
}

function fold(cls, summaryNodes, bodyFn) {
  const d = el('details', { class: `fold ${cls}` }, el('summary', {}, el('span', { class: 'chev' }, '▶'), ...summaryNodes));
  let filled = false;
  d.addEventListener('toggle', () => {
    if (d.open && !filled) { filled = true; d.append(el('div', { class: 'fold-body' }, bodyFn())); }
  });
  return d;
}

function renderTool(b) {
  const { name, detail } = toolLabel(b.name, b.input);
  const r = b.result;
  const summary = [el('span', { class: 'label' }, el('span', { class: 'name' }, name), detail ? `  ${detail}` : '')];
  if (r && r.isError) summary.push(el('span', { class: 'err' }, '出错'));
  if (!r) summary.push(el('span', { class: 'muted' }, '无结果'));
  return fold('tool', summary, () => {
    const parts = [];
    const { command, ...rest } = b.input || {};
    if (b.name === 'Bash' && typeof command === 'string') {
      parts.push(el('div', { class: 'sub' }, '命令'), longText(command, 'pre', 'bash'));
      if (Object.keys(rest).length) parts.push(el('div', { class: 'sub' }, '参数'), longText(JSON.stringify(rest, null, 2), 'pre', 'json'));
    } else {
      parts.push(el('div', { class: 'sub' }, '输入'), longText(JSON.stringify(b.input, null, 2), 'pre', 'json'));
    }
    if (r) {
      // 读文件的结果按文件扩展名着色，其他工具的结果保持纯文本
      const resultLang = !r.isError && b.name === 'Read' ? Highlight.langOfPath(b.input.file_path) : null;
      parts.push(el('div', { class: 'sub' }, r.isError ? '结果（出错）' : '结果'));
      if (r.text) parts.push(longText(r.text, r.isError ? 'pre error' : 'pre', resultLang));
      if (r.images.length) parts.push(el('div', { class: 'tool-images' }, r.images.map((src) => el('img', { src, alt: '工具返回的图片' }))));
    }
    return parts;
  });
}

function renderThinking(b) {
  const secs = b.ms ? `思考了 ${Math.max(1, Math.round(b.ms / 1000))} 秒` : '思考过程';
  if (!b.text) return el('div', { class: 'fold thinking quiet', title: '思考内容没有保存在记录里' }, `✻ ${secs}`);
  return fold('thinking', [el('span', { class: 'label' }, `✻ ${secs}`)], () => b.text);
}

function renderSystem(b) {
  return el('div', { class: 'sys-item system-only' },
    fold('system', [el('span', { class: 'label' }, `⚙ ${b.label}`)], () => longText(b.text, 'pre')));
}

// ---------- 渲染一个会话 ----------
function renderAssistant(item, sessionCwd) {
  linkBase = item.cwd || sessionCwd || '';
  const box = el('div', { class: 'msg msg-assistant' });
  let tools = null;
  for (const b of item.blocks) {
    if (b.type === 'tool') {
      if (!tools) { tools = el('div', { class: 'tool-group' }); box.append(tools); }
      tools.append(renderTool(b));
      continue;
    }
    // 系统上下文默认隐藏，不打断连续的工具调用
    if (b.type === 'system') { (tools || box).append(renderSystem(b)); continue; }
    tools = null;
    if (b.type === 'text') box.append(el('div', { class: 'prose', html: md(b.text) }));
    else if (b.type === 'thinking') box.append(renderThinking(b));
  }
  box.append(el('div', { class: 'time' }, fullTime(item.ts), item.model ? ` · ${item.model}` : ''));
  return box;
}

function renderUser(item) {
  const bubble = el('div', { class: 'bubble' }, item.text);
  for (const src of item.images || []) bubble.append(el('img', { src, alt: '用户发送的图片' }));
  return el('div', { class: 'msg msg-user' }, bubble, el('div', { class: 'time' }, fullTime(item.ts)));
}

function renderSession(data) {
  const conv = $('conversation');
  conv.replaceChildren();
  $('topTitle').textContent = data.title;
  document.title = `${data.title} · 会话查看器`;
  const meta = el('div', { class: 'session-meta' },
    el('h1', {}, data.title),
    el('div', { class: 'row' },
      el('span', {}, `开始于 ${fullTime(data.start)}`),
      el('span', {}, `最后活动 ${fullTime(data.end)}`),
      data.model ? el('span', {}, data.model) : null,
      data.accounts.length ? el('span', {}, `桌面端账号目录：${data.accounts.join('、')}`) : el('span', {}, '不在桌面端侧边栏中')),
    el('div', { class: 'row' }, el('span', {}, '工作目录：', el('code', {}, data.cwd || '未知'))),
    el('div', { class: 'row' }, el('span', {}, '记录文件：', el('code', {}, data.path))));
  conv.append(meta);
  for (const item of data.items) {
    if (item.kind === 'user') conv.append(renderUser(item));
    else if (item.kind === 'assistant') conv.append(renderAssistant(item, data.cwd));
    else if (item.kind === 'system') conv.append(renderSystem(item));
    else if (item.kind === 'compact') {
      linkBase = data.cwd || '';
      conv.append(el('div', { class: 'compact' }, '—— 之前的对话已被压缩 ——',
        fold('system', [el('span', { class: 'label' }, '查看压缩摘要')], () => el('div', { class: 'prose', html: md(item.text) }))));
    }
  }
  $('scroller').scrollTop = 0;
}

// ---------- 侧边栏 ----------
let sessions = [];
let currentKey = null;
const keyOf = (s) => `${s.project}/${s.id}`;

function renderList() {
  const q = $('search').value.trim().toLowerCase();
  const showArchived = $('showArchived').checked;
  const list = $('sessionList');
  list.replaceChildren();
  const shown = sessions.filter((s) => (showArchived || !s.archived) &&
    (!q || `${s.title}\n${s.firstPrompt}\n${s.cwd}`.toLowerCase().includes(q)));
  const groups = new Map();
  for (const s of shown) {
    const g = s.noFolder ? '没有项目文件夹' : baseName(s.cwd) || s.project;
    if (!groups.has(g)) groups.set(g, []);
    groups.get(g).push(s);
  }
  for (const [name, items] of groups) {
    list.append(el('div', { class: 'group-title', title: items[0].cwd }, name));
    for (const s of items) {
      const btn = el('button', {
        class: `session-item${keyOf(s) === currentKey ? ' active' : ''}${s.archived ? ' archived' : ''}`,
        type: 'button', title: s.firstPrompt,
        onclick: () => openSession(s),
      }, el('span', { class: 't' }, s.title),
      el('span', { class: 'm' }, `${relTime(s.end)} · ${s.turns} 轮${s.archived ? ' · 已归档' : ''}`));
      list.append(btn);
    }
  }
  if (!shown.length) {
    const empty = el('div', { class: 'muted pad' }, sessions.length ? '没有匹配的会话' : listMessage);
    if (!sessions.length && source === 'official' && listMessage !== '正在读取…') {
      empty.append(el('br'), el('button', { class: 'more', onclick: () => selectSource('backup') }, '切换到本地备份'));
    }
    list.append(empty);
  }
}

const welcome = $('conversation').firstElementChild;
const sourceButtons = [...document.querySelectorAll('[data-source]')];
let source, listRequest, detailRequest, listMessage;

function clearSession() {
  detailRequest?.abort();
  currentKey = null;
  document.title = '会话查看器';
  $('topTitle').textContent = '选择一个会话';
  $('conversation').replaceChildren(welcome);
  history.replaceState(null, '', location.pathname + location.search);
}

async function openSession(s, refreshing = false) {
  detailRequest?.abort();
  detailRequest = new AbortController();
  const { signal } = detailRequest;
  const scroll = refreshing ? $('scroller').scrollTop : 0;
  currentKey = keyOf(s);
  history.replaceState(null, '', `#${source}/${encodeURIComponent(s.project)}/${encodeURIComponent(s.id)}`);
  renderList();
  if (!refreshing) {
    $('sidebar').classList.remove('open');
    $('topTitle').textContent = s.title;
    $('conversation').replaceChildren(el('div', { class: 'empty muted' }, '正在读取…'));
  }
  try {
    const query = new URLSearchParams({ source, project: s.project, id: s.id });
    const res = await fetch('/api/session?' + query, { signal });
    const data = await res.json();
    if (signal.aborted) return;
    if (data.error) throw new Error(data.error);
    renderSession(data);
    $('scroller').scrollTop = scroll;
  } catch (err) {
    if (!signal.aborted) $('conversation').replaceChildren(el('div', { class: 'empty' }, '读取失败：' + err.message));
  }
}

async function loadList(next, initialKey = null) {
  const refreshing = source === next;
  listRequest?.abort();
  listRequest = new AbortController();
  const { signal } = listRequest;
  source = next;
  const selected = sourceButtons.find(btn => btn.dataset.source === source);
  for (const btn of sourceButtons) btn.setAttribute('aria-pressed', String(btn === selected));
  if (!refreshing) {
    clearSession();
    sessions = [];
    $('search').value = '';
    $('sessionList').scrollTop = 0;
    $('sidebarFoot').textContent = selected.textContent;
  }
  $('refresh').disabled = true;
  listMessage = '正在读取…';
  renderList();
  try {
    const res = await fetch('/api/sessions?source=' + source, { signal });
    const data = await res.json();
    if (signal.aborted) return;
    if (data.error) throw new Error(data.error);
    sessions = data.sessions;
    listMessage = source === 'official'
      ? (data.exists ? '官方目录中暂无会话' : '未找到 Claude 会话目录')
      : (data.exists ? '暂无备份会话' : '未找到本地备份目录');
    const path = data.projectsDir.replace(/^\/Users\/[^/]+\//, '~/');
    $('sidebarFoot').replaceChildren(`${sessions.length} 个会话 · ${selected.textContent}`,
      el('code', { title: data.projectsDir }, path));
    const target = sessions.find(s => keyOf(s) === (initialKey || currentKey));
    if (target) await openSession(target, refreshing);
    else {
      if (currentKey) clearSession();
      renderList();
    }
    if (refreshing && !signal.aborted) toast('会话列表已刷新');
  } catch (err) {
    if (signal.aborted) return;
    listMessage = '读取失败：' + err.message;
    if (sessions.length) toast(listMessage);
    else renderList();
  } finally {
    if (!signal.aborted) $('refresh').disabled = false;
  }
}

function selectSource(next) {
  if (next === source) return;
  storage('source', next);
  loadList(next);
}

function initSources() {
  for (const btn of sourceButtons) btn.onclick = () => selectSource(btn.dataset.source);
  $('refresh').onclick = () => loadList(source);
  $('custom').onclick = () => toast('自定义目录暂未开放');
  // 旧版链接只有项目和会话 ID，默认来自本地备份。
  const parts = location.hash.slice(1).split('/');
  const saved = storage('source') === 'backup' ? 'backup' : 'official';
  const name = parts.length === 3 ? parts.shift() : 'backup';
  if (parts.length === 2 && sourceButtons.some(btn => btn.dataset.source === name)) {
    try {
      const key = parts.map(decodeURIComponent).join('/');
      loadList(name, key);
      return;
    } catch (_) { /* 忽略损坏的链接 */ }
  }
  loadList(saved);
}

// 优先用 Clipboard API；它在部分内嵌浏览器或页面没有焦点时会被拒绝，再退回 execCommand
async function copyText(text) {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch (_) {
    const area = el('textarea', { readonly: '', style: null });
    area.value = text;
    area.className = 'offscreen';
    document.body.append(area);
    area.select();
    let ok = false;
    try { ok = document.execCommand('copy'); } catch (_) { ok = false; }
    area.remove();
    return ok;
  }
}

let toastTimer = null;
function toast(text) {
  let node = $('toast');
  if (!node) { node = el('div', { id: 'toast', class: 'toast', role: 'status' }); document.body.append(node); }
  node.textContent = text;
  node.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => node.classList.remove('show'), 1800);
}

// ---------- 设置与事件 ----------
function applyTheme(theme) {
  if (theme) document.documentElement.setAttribute('data-theme', theme);
  else document.documentElement.removeAttribute('data-theme');
}

function init() {
  applyTheme(storage('theme'));
  $('themeBtn').addEventListener('click', () => {
    const dark = getComputedStyle(document.documentElement).colorScheme === 'dark';
    const next = dark ? 'light' : 'dark';
    applyTheme(next);
    storage('theme', next);
  });

  const showSystem = $('showSystem');
  showSystem.checked = storage('showSystem') === '1';
  const syncSystem = () => document.body.classList.toggle('hidden-system', !showSystem.checked);
  showSystem.addEventListener('change', () => { storage('showSystem', showSystem.checked ? '1' : '0'); syncSystem(); });
  syncSystem();

  $('search').addEventListener('input', renderList);
  $('showArchived').addEventListener('change', renderList);
  $('menuBtn').addEventListener('click', () => $('sidebar').classList.toggle('open'));
  document.addEventListener('keydown', (e) => {
    if (e.key === '/' && document.activeElement !== $('search')) { e.preventDefault(); $('search').focus(); }
  });
  const copyFilePath = async (node) => {
    const ok = await copyText(node.dataset.path);
    toast(ok ? `已复制路径：${node.dataset.path}` : '复制失败，浏览器不允许访问剪贴板');
  };
  document.addEventListener('keydown', (e) => {
    const link = e.target.closest && e.target.closest('.file-link');
    if (link && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); copyFilePath(link); }
  });
  document.addEventListener('click', (e) => {
    const link = e.target.closest('.file-link');
    if (link) { copyFilePath(link); return; }
    const btn = e.target.closest('.copy');
    if (!btn) return;
    const code = btn.closest('.code').querySelector('code').textContent;
    copyText(code).then((ok) => {
      btn.textContent = ok ? '已复制' : '复制失败';
      setTimeout(() => { btn.textContent = '复制'; }, 1200);
    });
  });
  initSources();
}

init();
