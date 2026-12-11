// Every line below breaks one design rule. scripts/check-design-test.sh expects 9 hits.
Text("a").foregroundStyle(.orange)
Text("b").foregroundStyle(Color.accentColor)
Text("c").padding(.leading, 4)
HStack(spacing: 6) {}
Text("d").frame(width: 300)
Text("e").font(.system(size: 13))
RoundedRectangle(cornerRadius: 8)
Text("f").opacity(0.5)
let c = Color(red: 1, green: 0, blue: 0)
Image(systemName: "x").foregroundStyle(.white)
let n = NSColor.systemRed
let w = Color(white: 0.5)
Text("g").padding([.leading, .trailing], 4)
Spacer(minLength: 8)
Text("h").cornerRadius(8)
let f = NSFont.systemFont(ofSize: 13)
Text("i").lineSpacing(4)
Text("j").padding(Theme.Space.s + 4)
var size: CGFloat = 20
let top = frame.height * 0.18
shape.strokeBorder(.separator, lineWidth: 0.5)
Text("k").frame(minWidth: large ? 26 : 18)
Text("l").padding(3) // design-ok
