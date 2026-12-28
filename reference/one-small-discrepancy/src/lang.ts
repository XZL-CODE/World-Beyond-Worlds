/**
 * 界面语言。最初用哪种由 index.html 开头的脚本决定，这里管途中切换：
 * 凡是用 put 写上去的话，换语言时都会跟着换，包括已经显示着的。
 */
export type Lang = 'en' | 'zh';
export type Line = Readonly<Record<Lang, string>>;

const TAG: Record<Lang, string> = { en: 'en', zh: 'zh-CN' };

export class Tongue {
  lang: Lang;
  private readonly bound = new Map<Element, Map<string, Line>>();

  constructor() {
    this.lang = document.documentElement.lang.startsWith('zh') ? 'zh' : 'en';
  }

  /** 把一句话写到元素里；给出 attr 时写成属性 */
  put(el: Element, line: Line, attr = ''): void {
    const lines = this.bound.get(el) ?? new Map<string, Line>();
    lines.set(attr, line);
    this.bound.set(el, lines);
    this.write(el, line, attr);
  }

  use(lang: Lang): void {
    this.lang = lang;
    document.documentElement.lang = TAG[lang];
    try {
      localStorage.setItem('osd.lang', lang);
    } catch {
      // 有的浏览器或沙盒不让存，下次再按浏览器的语言选
    }
    for (const [el, lines] of this.bound) {
      if (!el.isConnected) this.bound.delete(el);
      else for (const [attr, line] of lines) this.write(el, line, attr);
    }
  }

  private write(el: Element, line: Line, attr: string): void {
    const text = line[this.lang];
    if (attr) el.setAttribute(attr, text);
    // 中文里的空格都在字母和数字旁边，那里不该断行
    else el.textContent = this.lang === 'zh' ? text.replaceAll(' ', '\u00a0') : text;
  }
}
