// Token forms: no hits expected.
Text("a").foregroundStyle(Theme.Tint.attention)
Text("b").foregroundStyle(.secondary)
Text("c").padding(.leading, Theme.Space.xs)
HStack(spacing: Theme.Space.s) {}
Text("d").frame(width: Theme.Layout.appList).frame(maxWidth: .infinity)
Text("e").font(Theme.Font.sidebarItem)
Theme.Radius.shape(Theme.Radius.medium)
Text("f").opacity(Theme.Fade.dimmed)
Text("g").padding(.leading, 3) // design-ok: test of the opt-out
VStack(spacing: 0) {}
Text(".red and Color.gray are just words here")
Text("m").foregroundStyle(Theme.Tint.ok) // was .green
