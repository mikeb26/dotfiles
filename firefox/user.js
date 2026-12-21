// Firefox: Ghostty's look for web pages. The window itself follows GTK
// (dark, JetBrowns Mono 12) from gtk/. Firefox applies this file at
// every start; a change made in Settings lasts until the next start.

// Pages that don't pick a font: JetBrowns Mono at 12 points (16
// pixels, which Firefox doubles at 2x)
user_pref("font.default.x-western", "sans-serif");
user_pref("font.name.sans-serif.x-western", "JetBrowns Mono");
user_pref("font.name.monospace.x-western", "JetBrowns Mono");
user_pref("font.size.variable.x-western", 16);
user_pref("font.size.monospace.x-western", 16);

// Ask web pages for their dark style
user_pref("layout.css.prefers-color-scheme.content-override", 0);
