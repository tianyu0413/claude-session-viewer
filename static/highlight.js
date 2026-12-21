'use strict';

// 不依赖第三方库的轻量语法高亮：每种语言是一组 [类名, 正则] 规则，按顺序匹配，
// 匹配到的片段包成 <span class="tok-类名">，其余原样输出。所有文本都先转义。
// 规则里的正则只能用非捕获分组 (?:...)，因为用捕获分组的序号来判断命中的是哪条规则。
const Highlight = (() => {
  const ESC = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
  const esc = (s) => s.replace(/[&<>"']/g, (c) => ESC[c]);
  const words = (list) => `\\b(?:${list.trim().split(/\s+/).join('|')})\\b`;
  const MAX = 100000;

  const DQ = String.raw`"(?:[^"\\\n]|\\.)*"`;
  const SQ = String.raw`'(?:[^'\\\n]|\\.)*'`;
  const BT = String.raw`\x60(?:[^\x60\\]|\\.)*\x60`;
  const NUM = String.raw`\b(?:0[xX][\da-fA-F_]+|0[bB][01_]+|\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?)\b`;
  const C_COMMENT = String.raw`\/\/.*|\/\*[\s\S]*?\*\/`;
  const CALL = String.raw`\b[A-Za-z_$][\w$]*(?=\s*\()`;

  const LANGS = {
    python: [
      ['com', String.raw`#.*`],
      ['str', String.raw`\b[rRbBfFuU]{0,2}(?:"""[\s\S]*?"""|'''[\s\S]*?'''|${DQ}|${SQ})`],
      ['meta', String.raw`@[\w.]+`],
      ['kw', words(`and as assert async await break class continue def del elif else except finally for from global
        if import in is lambda nonlocal not or pass raise return try while with yield match case`)],
      ['lit', words('None True False self cls')],
      ['builtin', words(`print len range dict list set tuple str int float bool open isinstance super enumerate zip
        map filter sorted min max sum any all type repr hasattr getattr setattr`)],
      ['num', NUM],
      ['fn', CALL],
    ],
    js: [
      ['com', C_COMMENT],
      ['str', `${DQ}|${SQ}|${BT}`],
      ['kw', words(`const let var function return if else for while do break continue new class extends import export
        from default async await try catch finally throw typeof instanceof in of switch case delete void yield static
        get set interface type enum implements readonly private public protected as satisfies declare namespace keyof`)],
      ['lit', words('this super null undefined true false NaN Infinity')],
      ['builtin', words('console window document Object Array String Number Boolean Promise Map Set JSON Math Date Error RegExp require module')],
      ['num', NUM],
      ['fn', CALL],
    ],
    json: [
      ['attr', `${DQ}(?=\\s*:)`],
      ['str', DQ],
      ['lit', words('true false null')],
      ['num', String.raw`-?\b\d+(?:\.\d+)?(?:[eE][+-]?\d+)?\b`],
    ],
    bash: [
      ['com', String.raw`(?<=^|\s)#.*`],
      ['str', `${DQ}|${SQ}`],
      ['var', String.raw`\$\{[^}\n]*\}|\$[\w@#?*!$-]`],
      ['kw', words('if then else elif fi for in do done while until case esac function return export local readonly declare set unset source exit')],
      ['attr', String.raw`(?<=\s)--?[A-Za-z][\w-]*`],
      ['fn', String.raw`(?<=^\s*|[|;&(]\s*|\b(?:sudo|then|do|else|exec|xargs)\s+)[A-Za-z_./~][\w./~+-]*`],
      ['num', String.raw`(?<=\s)\d+\b`],
    ],
    html: [
      ['com', String.raw`<!--[\s\S]*?-->`],
      ['meta', String.raw`<![A-Za-z][^>]*>`],
      ['tag', String.raw`<\/?[A-Za-z][\w:-]*|\/?>`],
      ['attr', String.raw`(?<=\s)[A-Za-z_:@][\w:.-]*(?=\s*=)`],
      ['str', `${DQ}|${SQ}`],
    ],
    css: [
      ['com', String.raw`\/\*[\s\S]*?\*\/`],
      ['str', `${DQ}|${SQ}`],
      ['kw', String.raw`@[\w-]+|!important`],
      ['attr', String.raw`(?<=[{;\s])-{0,2}[A-Za-z][\w-]*(?=\s*:(?!:))`],
      ['num', String.raw`#[\da-fA-F]{3,8}\b|-?\b\d+(?:\.\d+)?(?:px|em|rem|%|vh|vw|vmin|vmax|s|ms|deg|fr|ch)?\b`],
      ['fn', String.raw`\b[\w-]+(?=\()`],
    ],
    yaml: [
      ['com', String.raw`(?<=^|\s)#.*`],
      ['attr', String.raw`(?<=^\s*(?:-\s+)?)[\w.$/-][\w .$/-]*?(?=\s*:(?:\s|$))`],
      ['str', `${DQ}|${SQ}`],
      ['lit', words('true false null yes no on off')],
      ['num', NUM],
    ],
    sql: [
      ['com', String.raw`--.*|\/\*[\s\S]*?\*\/`],
      ['str', SQ],
      ['kw', `(?:${words(`select from where insert into update delete join left right inner outer full cross on group by
        order limit offset create table view index drop alter add column values set and or not null is as distinct
        having union all exists in between like case when then else end primary key foreign references default with
        returning begin commit rollback asc desc`)})`],
      ['num', NUM],
      ['fn', CALL],
    ],
    clike: [
      ['com', C_COMMENT],
      ['meta', String.raw`^\s*#\s*\w+.*`],
      ['str', `${DQ}|${BT}|'(?:[^'\\\n]|\\.){1,2}'`],
      ['kw', words(`func fn let mut pub struct impl enum trait use mod crate package import type interface return if else
        for while loop match switch case default break continue go defer chan map var const static class public private
        protected void int uint float double char bool long short byte string new delete where async await move ref dyn
        extends implements final override virtual namespace using include typedef unsafe throws throw try catch finally
        guard val fun object when`)],
      ['lit', words('nil null None Some Ok Err true false self Self this super')],
      ['num', NUM],
      ['fn', CALL],
    ],
    diff: [
      ['meta', String.raw`^(?:@@.*|diff .*|index .*|\+\+\+ .*|--- .*)`],
      ['ins', String.raw`^\+.*`],
      ['del', String.raw`^-.*`],
    ],
  };

  const ALIASES = {
    py: 'python', python3: 'python',
    javascript: 'js', jsx: 'js', mjs: 'js', cjs: 'js', ts: 'js', typescript: 'js', tsx: 'js',
    jsonc: 'json', json5: 'json', jsonl: 'json',
    sh: 'bash', shell: 'bash', zsh: 'bash', console: 'bash', shellscript: 'bash', command: 'bash',
    xml: 'html', svg: 'html', vue: 'html', htm: 'html', plist: 'html',
    scss: 'css', less: 'css',
    yml: 'yaml', toml: 'yaml', ini: 'yaml',
    patch: 'diff',
    c: 'clike', h: 'clike', cpp: 'clike', cc: 'clike', hpp: 'clike', go: 'clike', rust: 'clike', rs: 'clike',
    java: 'clike', kotlin: 'clike', kt: 'clike', swift: 'clike', cs: 'clike', csharp: 'clike', scala: 'clike',
    dart: 'clike', php: 'clike',
  };

  const compiled = {};
  function spec(name) {
    if (!compiled[name]) {
      const rules = LANGS[name];
      compiled[name] = {
        re: new RegExp(rules.map(([, src]) => `(${src})`).join('|'), name === 'sql' ? 'gmi' : 'gm'),
        classes: rules.map(([cls]) => cls),
      };
    }
    return compiled[name];
  }

  // 没写语言时按内容猜一个
  function detect(code) {
    const s = code.trim();
    if (/^[[{]/.test(s)) { try { JSON.parse(s); return 'json'; } catch (_) { /* 不是 JSON */ } }
    if (/^(?:diff --git|@@ |--- )/m.test(s) && /^[+-]/m.test(s)) return 'diff';
    if (/^\s*(?:def |class \w+.*:|import \w+|from [\w.]+ import )/m.test(s)) return 'python';
    if (/^\s*(?:const |let |function |import .* from |export )/m.test(s)) return 'js';
    if (/^\s*</.test(s) && />\s*$/.test(s)) return 'html';
    if (/^(?:#!.*sh|\$ |(?:cd|ls|git|npm|pip3?|python3?|brew|curl|cp|mv|mkdir|claude|sudo|export) )/m.test(s)) return 'bash';
    return null;
  }

  function resolve(lang, code) {
    const key = (lang || '').toLowerCase();
    if (LANGS[key]) return key;
    if (ALIASES[key]) return ALIASES[key];
    if (!key || key === 'text' || key === 'plain' || key === 'txt') return detect(code);
    return null;
  }

  function langOfPath(path) {
    const m = /\.([A-Za-z0-9]+)$/.exec(path || '');
    return m ? resolve(m[1].toLowerCase(), '') : null;
  }

  function toHtml(code, lang) {
    const name = code.length <= MAX ? resolve(lang, code) : null;
    if (!name) return esc(code);
    const { re, classes } = spec(name);
    let out = '';
    let last = 0;
    for (const m of code.matchAll(re)) {
      if (!m[0]) continue;
      const cls = classes[m.slice(1).findIndex((g) => g !== undefined)];
      out += `${esc(code.slice(last, m.index))}<span class="tok-${cls}">${esc(m[0])}</span>`;
      last = m.index + m[0].length;
    }
    return out + esc(code.slice(last));
  }

  return { toHtml, resolve, langOfPath };
})();
