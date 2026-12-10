# SYNTAX - PC Optimization Tool  v4.5
# ------------------------------------
# A safe, transparent Windows optimizer. Every action is logged to
# %LOCALAPPDATA%\SYNTAX\syntax.log. Auto Tune backs up every setting it
# changes (power plan, CPU boost, Game Mode, GPU scheduling) and can revert
# them in one click. SYNTAX never changes clock speeds or voltages - for real
# overclocking it opens your hardware maker's own tool.
#
# Run:  extract the ZIP, then double-click "Launch SYNTAX.bat"
# Requires: Windows 10 / 11, Windows PowerShell 5.1 (built in)

# ---------------------------------------------------------------- elevation
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`""
    exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

trap {
    [void][Windows.Forms.MessageBox]::Show("SYNTAX could not start:`n`n$($_.Exception.Message)`n`nLine $($_.InvocationInfo.ScriptLineNumber)", "SYNTAX - Error", "OK", "Error")
    exit 1
}

# ================================================================ OWNER SETTINGS
# Filled in automatically by SYNTAX-KeyGen.ps1 - do not edit by hand.
$LicensePublicKey = 'RUNTMSAAAACCQqoP3/Q2laSuGgi2xURJlO7Ra/NA0V+pQIIkrG0BvvJ3abvQo9eiQj+i7Ubsysaks2smRrMdn7MBKrfQiNz/'
# Optional: your Discord invite (e.g. https://discord.gg/abc123). Leave '' to hide the Discord button.
$DiscordInvite = ''
# Version of this copy. Auto-update installs anything newer that you publish with KeyGen.
$AppVersion = '4.7'
# Auto-update: the web folder holding version.txt, SYNTAX.ps1 and SYNTAX.ps1.sig, e.g.
# https://raw.githubusercontent.com/yourname/syntax-updates/main/   ('' = auto-update off)
$UpdateBaseUrl = 'https://raw.githubusercontent.com/Dev-b5k/syntax-updates/main/'
# ================================================================

# ---------------------------------------------------------------- custom controls
$cs = @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public class SxBox : Control
{
    public int Radius = 10;
    public Color Fill = Color.Transparent;
    public Color Border = Color.Transparent;
    public Color GradientTo = Color.Empty;
    public Color HoverFill = Color.Empty;
    public Color HoverBorder = Color.Empty;
    public bool Hoverable = false;
    public bool Accent = false;
    public Color AccentColor = Color.FromArgb(255, 122, 26);
    public string Icon = null;
    public Font IconFont = null;
    public Color IconColor = Color.Empty;
    public ContentAlignment Align = ContentAlignment.MiddleCenter;
    public int PadLeft = 12;
    bool hover;

    public SxBox()
    {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                 ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent;
        ForeColor = Color.White;
    }

    protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { hover = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
    protected override void OnTextChanged(EventArgs e) { Invalidate(); base.OnTextChanged(e); }

    public static GraphicsPath RoundRect(RectangleF r, float rad)
    {
        GraphicsPath p = new GraphicsPath();
        if (rad <= 0) { p.AddRectangle(r); return p; }
        float d = rad * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }

    static Color Dim(Color c)
    {
        if (c.A == 0) return c;
        return Color.FromArgb(c.A, (int)(c.R * 0.4 + 12 * 0.6), (int)(c.G * 0.4 + 9 * 0.6), (int)(c.B * 0.4 + 8 * 0.6));
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        if (Width < 2 || Height < 2) return;
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        bool h = hover && Hoverable && Enabled;
        Color f = (h && !HoverFill.IsEmpty) ? HoverFill : Fill;
        Color b = (h && !HoverBorder.IsEmpty) ? HoverBorder : Border;
        Color g2 = GradientTo;
        Color fc = Enabled ? ForeColor : Dim(ForeColor);
        if (!Enabled) { f = Dim(f); b = Dim(b); if (!g2.IsEmpty) g2 = Dim(g2); }

        RectangleF r = new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f);
        float rad = Math.Min(Radius, Math.Min(Width, Height) / 2f - 1);
        using (GraphicsPath p = RoundRect(r, rad))
        {
            if (f.A > 0)
            {
                if (!g2.IsEmpty)
                    using (LinearGradientBrush br = new LinearGradientBrush(new RectangleF(0, -1, Width, Height + 2), f, g2, LinearGradientMode.Vertical)) g.FillPath(br, p);
                else
                    using (SolidBrush br = new SolidBrush(f)) g.FillPath(br, p);
            }
            if (b.A > 0) using (Pen pen = new Pen(b, 1f)) g.DrawPath(pen, p);
        }
        if (Accent) using (SolidBrush br = new SolidBrush(AccentColor)) g.FillRectangle(br, 0, Height / 2f - 9, 3, 18);

        TextFormatFlags baseFlags = TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix |
                                    TextFormatFlags.EndEllipsis | TextFormatFlags.NoPadding;
        bool hasIcon = !string.IsNullOrEmpty(Icon) && IconFont != null;
        bool hasText = !string.IsNullOrEmpty(Text);
        if (hasIcon)
        {
            Color ic = IconColor.IsEmpty ? fc : (Enabled ? IconColor : Dim(IconColor));
            Rectangle ir = hasText ? new Rectangle(PadLeft, 0, 20, Height) : ClientRectangle;
            TextRenderer.DrawText(g, Icon, IconFont, ir, ic, baseFlags | TextFormatFlags.HorizontalCenter);
        }
        if (hasText)
        {
            Rectangle tr;
            TextFormatFlags fl = baseFlags;
            if (hasIcon) tr = new Rectangle(PadLeft + 30, 0, Width - PadLeft - 36, Height);
            else if (Align == ContentAlignment.MiddleLeft) tr = new Rectangle(PadLeft, 0, Width - PadLeft - 6, Height);
            else { tr = ClientRectangle; fl |= TextFormatFlags.HorizontalCenter; }
            TextRenderer.DrawText(g, Text, Font, tr, fc, fl);
        }
    }
}

public class SxArt : Control
{
    public string Kind = "glyph";
    public string Glyph = "";
    public Font GlyphFont = null;
    public string Label = "S";
    public int Value = 0;
    public bool Active = false;
    public float Angle = 0f;
    public float[] Data = new float[0];
    public Color Accent = Color.FromArgb(255, 122, 26);
    public bool Glowing = true;
    public int RankTier = -1;
    public static Image Logo = null;

    public SxArt()
    {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                 ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent;
    }

    static Color A(int a, Color c) { return Color.FromArgb(Math.Max(0, Math.Min(255, a)), c.R, c.G, c.B); }

    static Color Mix(Color a, Color b, float t)
    {
        return Color.FromArgb(a.A + (int)((b.A - a.A) * t), a.R + (int)((b.R - a.R) * t), a.G + (int)((b.G - a.G) * t), a.B + (int)((b.B - a.B) * t));
    }

    static Color Gray(Color c)
    {
        int v = 46 + (int)(c.R * 0.3 + c.G * 0.59 + c.B * 0.11) / 4;
        return Color.FromArgb(c.A, v, v, v);
    }

    static readonly Color[] RankHi = {
        Color.FromArgb(240, 176, 116), Color.FromArgb(242, 246, 252), Color.FromArgb(255, 230, 130), Color.FromArgb(185, 250, 245),
        Color.FromArgb(135, 250, 175), Color.FromArgb(185, 218, 255), Color.FromArgb(255, 150, 125) };
    static readonly Color[] RankLo = {
        Color.FromArgb(118, 60, 26), Color.FromArgb(112, 120, 136), Color.FromArgb(176, 116, 8), Color.FromArgb(36, 132, 144),
        Color.FromArgb(8, 116, 58), Color.FromArgb(38, 66, 196), Color.FromArgb(150, 18, 58) };

    static GraphicsPath Shield(float cx, float cy, float r)
    {
        GraphicsPath p = new GraphicsPath();
        float w = r * 0.8f, top = cy - r * 0.86f, side = cy + r * 0.12f;
        p.AddLine(cx - w, top + r * 0.06f, cx - r * 0.22f, top);
        p.AddLine(cx - r * 0.22f, top, cx, top - r * 0.12f);
        p.AddLine(cx, top - r * 0.12f, cx + r * 0.22f, top);
        p.AddLine(cx + r * 0.22f, top, cx + w, top + r * 0.06f);
        p.AddLine(cx + w, top + r * 0.06f, cx + w, side);
        p.AddBezier(cx + w, side, cx + w, cy + r * 0.55f, cx + r * 0.35f, cy + r * 0.82f, cx, cy + r);
        p.AddBezier(cx, cy + r, cx - r * 0.35f, cy + r * 0.82f, cx - w, cy + r * 0.55f, cx - w, side);
        p.CloseFigure();
        return p;
    }

    public static void DrawRank(Graphics g, float cx, float cy, float r, int tier, bool active, float maxGlow)
    {
        tier = Math.Max(0, Math.Min(6, tier));
        Color hi = RankHi[tier], lo = RankLo[tier];
        Color gold1 = Color.FromArgb(255, 238, 150), gold2 = Color.FromArgb(196, 136, 18);
        if (!active) { hi = Gray(hi); lo = Gray(lo); gold1 = Gray(gold1); gold2 = Gray(gold2); }
        Color dark = Color.FromArgb(20, 17, 16);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        if (active) Glow(g, cx, cy, Math.Min(r * 1.65f, maxGlow), A(tier >= 5 ? 110 : 75, hi));

        if (tier >= 3)
        {
            for (int side = -1; side <= 1; side += 2)
            {
                for (int f = 0; f < 3; f++)
                {
                    float fy = cy - r * 0.48f + f * r * 0.27f;
                    float len = r * (0.6f - f * 0.13f);
                    float x0 = cx + side * r * 0.6f;
                    PointF[] pts = {
                        new PointF(x0, fy),
                        new PointF(x0 + side * len, fy - r * 0.18f + f * r * 0.05f),
                        new PointF(x0 + side * len * 0.82f, fy + r * 0.1f),
                        new PointF(x0, fy + r * 0.2f) };
                    using (LinearGradientBrush b = new LinearGradientBrush(new PointF(x0, fy - r * 0.2f), new PointF(x0 + side * (len + 1), fy + r * 0.2f), hi, lo))
                        g.FillPolygon(b, pts);
                    using (Pen p = new Pen(A(140, dark), 1f)) g.DrawPolygon(p, pts);
                }
            }
        }

        if (tier == 6)
        {
            float cyc = cy - r * 1.0f, cw = r * 0.52f;
            PointF[] crown = {
                new PointF(cx - cw, cyc + r * 0.2f), new PointF(cx - cw, cyc - r * 0.06f), new PointF(cx - cw * 0.5f, cyc + r * 0.07f),
                new PointF(cx, cyc - r * 0.22f), new PointF(cx + cw * 0.5f, cyc + r * 0.07f), new PointF(cx + cw, cyc - r * 0.06f),
                new PointF(cx + cw, cyc + r * 0.2f) };
            using (LinearGradientBrush b = new LinearGradientBrush(new RectangleF(cx - cw, cyc - r * 0.24f, cw * 2, r * 0.46f), gold1, gold2, LinearGradientMode.Vertical))
                g.FillPolygon(b, crown);
            using (Pen p = new Pen(A(160, dark), 1f)) g.DrawPolygon(p, crown);
        }

        RectangleF box = new RectangleF(cx - r, cy - r - 1, r * 2, r * 2 + 2);
        using (GraphicsPath sh = Shield(cx, cy, r))
        {
            using (LinearGradientBrush b = new LinearGradientBrush(box, hi, lo, LinearGradientMode.Vertical)) g.FillPath(b, sh);
            using (Pen p = new Pen(A(220, Mix(lo, Color.Black, 0.45f)), Math.Max(1f, r * 0.04f))) g.DrawPath(p, sh);
        }
        using (GraphicsPath inner = Shield(cx, cy + r * 0.02f, r * 0.76f))
        {
            using (LinearGradientBrush b = new LinearGradientBrush(box, Mix(dark, lo, 0.4f), dark, LinearGradientMode.Vertical)) g.FillPath(b, inner);
            using (Pen p = new Pen(A(170, hi), Math.Max(1f, r * 0.025f))) g.DrawPath(p, inner);
        }

        float ec = cy - r * 0.02f;
        if (tier <= 3)
        {
            int n = tier + 1;
            float step = r * 0.2f, top = ec - (n - 1) * step / 2f - r * 0.07f;
            using (Pen p = new Pen(hi, Math.Max(1.5f, r * 0.1f)))
            {
                p.LineJoin = LineJoin.Round; p.StartCap = LineCap.Round; p.EndCap = LineCap.Round;
                for (int i = 0; i < n; i++)
                {
                    float y = top + i * step;
                    g.DrawLines(p, new PointF[] { new PointF(cx - r * 0.3f, y), new PointF(cx, y + r * 0.15f), new PointF(cx + r * 0.3f, y) });
                }
            }
        }
        else if (tier == 4)
        {
            float w2 = r * 0.3f, h2 = r * 0.4f, k = r * 0.12f;
            PointF[] oct = {
                new PointF(cx - w2 + k, ec - h2), new PointF(cx + w2 - k, ec - h2), new PointF(cx + w2, ec - h2 + k), new PointF(cx + w2, ec + h2 - k),
                new PointF(cx + w2 - k, ec + h2), new PointF(cx - w2 + k, ec + h2), new PointF(cx - w2, ec + h2 - k), new PointF(cx - w2, ec - h2 + k) };
            using (LinearGradientBrush b = new LinearGradientBrush(new RectangleF(cx - w2, ec - h2 - 1, w2 * 2, h2 * 2 + 2), hi, lo, LinearGradientMode.ForwardDiagonal)) g.FillPolygon(b, oct);
            RectangleF tbl = new RectangleF(cx - w2 * 0.45f, ec - h2 * 0.55f, w2 * 0.9f, h2 * 1.1f);
            using (SolidBrush b = new SolidBrush(A(70, Color.White))) g.FillRectangle(b, tbl);
            using (Pen p = new Pen(A(120, Color.White), 1f))
            {
                g.DrawLine(p, oct[0], new PointF(tbl.Left, tbl.Top)); g.DrawLine(p, oct[1], new PointF(tbl.Right, tbl.Top));
                g.DrawLine(p, oct[4], new PointF(tbl.Right, tbl.Bottom)); g.DrawLine(p, oct[5], new PointF(tbl.Left, tbl.Bottom));
                g.DrawPolygon(p, oct);
            }
        }
        else if (tier == 5)
        {
            float w2 = r * 0.4f, t = ec - r * 0.3f, mid = ec - r * 0.08f, bot = ec + r * 0.42f;
            PointF[] gem = { new PointF(cx - w2 * 0.55f, t), new PointF(cx + w2 * 0.55f, t), new PointF(cx + w2, mid), new PointF(cx, bot), new PointF(cx - w2, mid) };
            using (LinearGradientBrush b = new LinearGradientBrush(new RectangleF(cx - w2, t - 1, w2 * 2, bot - t + 2), Mix(hi, Color.White, 0.5f), lo, LinearGradientMode.Vertical)) g.FillPolygon(b, gem);
            using (Pen p = new Pen(A(150, Color.White), 1f))
            {
                g.DrawLine(p, cx - w2, mid, cx + w2, mid);
                g.DrawLine(p, cx - w2 * 0.2f, t, cx - w2 * 0.45f, mid); g.DrawLine(p, cx + w2 * 0.2f, t, cx + w2 * 0.45f, mid);
                g.DrawLine(p, cx - w2 * 0.45f, mid, cx, bot); g.DrawLine(p, cx + w2 * 0.45f, mid, cx, bot);
                g.DrawPolygon(p, gem);
            }
        }
        else
        {
            PointF[] star = new PointF[10];
            for (int i = 0; i < 10; i++)
            {
                double a = Math.PI / 180.0 * (i * 36 - 90);
                float rr = (i % 2 == 0) ? r * 0.38f : r * 0.16f;
                star[i] = new PointF(cx + (float)(Math.Cos(a) * rr), ec + (float)(Math.Sin(a) * rr));
            }
            using (LinearGradientBrush b = new LinearGradientBrush(new RectangleF(cx - r * 0.4f, ec - r * 0.4f, r * 0.8f, r * 0.8f), gold1, gold2, LinearGradientMode.Vertical)) g.FillPolygon(b, star);
            using (Pen p = new Pen(A(150, dark), 1f)) g.DrawPolygon(p, star);
        }
    }

    static void Glow(Graphics g, float cx, float cy, float r, Color c)
    {
        if (r < 1) return;
        using (GraphicsPath p = new GraphicsPath())
        {
            p.AddEllipse(cx - r, cy - r, r * 2, r * 2);
            using (PathGradientBrush b = new PathGradientBrush(p))
            {
                b.CenterColor = c;
                b.SurroundColors = new Color[] { A(0, c) };
                g.FillPath(b, p);
            }
        }
    }

    static void FillRR(Graphics g, float x, float y, float w, float h, float r, Color top, Color bottom, Color border)
    {
        if (w < 1 || h < 1) return;
        using (GraphicsPath p = SxBox.RoundRect(new RectangleF(x, y, w, h), Math.Min(r, Math.Min(w, h) / 2f)))
        {
            using (LinearGradientBrush b = new LinearGradientBrush(new RectangleF(x, y - 1, w, h + 2), top, bottom, LinearGradientMode.Vertical)) g.FillPath(b, p);
            if (border.A > 0) using (Pen pen = new Pen(border)) g.DrawPath(pen, p);
        }
    }

    static PointF[] Hex(float cx, float cy, float r)
    {
        PointF[] pts = new PointF[6];
        for (int i = 0; i < 6; i++)
        {
            double a = Math.PI / 180.0 * (60 * i - 90);
            pts[i] = new PointF(cx + (float)(r * Math.Cos(a)), cy + (float)(r * Math.Sin(a)));
        }
        return pts;
    }

    static void Rails(Graphics g, float x, float y, float w, float h)
    {
        FillRR(g, x - 16, y + h / 2 - 15, 9, 30, 3, Color.FromArgb(56, 48, 44), Color.FromArgb(30, 26, 24), Color.Empty);
        FillRR(g, x + w + 7, y + h / 2 - 15, 9, 30, 3, Color.FromArgb(56, 48, 44), Color.FromArgb(30, 26, 24), Color.Empty);
        using (Pen p = new Pen(Color.FromArgb(34, 28, 25), 1f))
        {
            g.DrawLine(p, 0, y + h / 2, x - 16, y + h / 2);
        }
    }

    void Emblem(Graphics g, float cx, float cy, float r)
    {
        if (Logo != null)
        {
            if (Glowing) Glow(g, cx, cy, Math.Min(r * 2.0f, Math.Min(Width, Height) / 2f), A(70, Accent));
            float aspect = (float)Logo.Width / Logo.Height;
            float lw = Math.Min(r * 2.7f, Width - 4), lh = lw / aspect;
            float maxH = Math.Min(r * 2.1f, Height - 4);
            if (lh > maxH) { lh = maxH; lw = lh * aspect; }
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.DrawImage(Logo, new RectangleF(cx - lw / 2, cy - lh / 2, lw, lh));
            return;
        }
        if (Glowing) Glow(g, cx, cy, Math.Min(r * 2.0f, Math.Min(Width, Height) / 2f), A(85, Accent));
        RectangleF box = new RectangleF(cx - r, cy - r - 1, r * 2, r * 2 + 2);
        using (LinearGradientBrush b = new LinearGradientBrush(box, Color.FromArgb(255, 178, 92), Color.FromArgb(190, 60, 6), LinearGradientMode.Vertical))
            g.FillPolygon(b, Hex(cx, cy, r));
        using (LinearGradientBrush b = new LinearGradientBrush(box, Color.FromArgb(48, 25, 12), Color.FromArgb(18, 11, 8), LinearGradientMode.Vertical))
            g.FillPolygon(b, Hex(cx, cy, r * 0.80f));
        using (Pen p = new Pen(A(150, Accent), Math.Max(1f, r * 0.03f))) g.DrawPolygon(p, Hex(cx, cy, r * 0.67f));
        using (Font f = new Font("Segoe UI", Math.Max(6f, r * 0.80f), FontStyle.Bold, GraphicsUnit.Pixel))
        using (StringFormat sf = new StringFormat())
        {
            sf.Alignment = StringAlignment.Center;
            sf.LineAlignment = StringAlignment.Center;
            g.TextRenderingHint = TextRenderingHint.AntiAlias;
            using (LinearGradientBrush b = new LinearGradientBrush(new RectangleF(cx - r, cy - r * 0.6f, r * 2, r * 1.2f), Color.White, Color.FromArgb(255, 190, 130), LinearGradientMode.Vertical))
                g.DrawString(Label, f, b, new RectangleF(cx - r, cy - r + r * 0.05f, r * 2, r * 2), sf);
        }
    }

    void Hero(Graphics g)
    {
        float w = Width, h = Height, cx = w / 2, cy = h / 2;
        using (Pen p = new Pen(Color.FromArgb(30, 24, 21), 7f))
        {
            for (int i = 0; i < 5; i++)
            {
                float y1 = h * 0.07f + i * 18, y2 = h * 0.93f - i * 18;
                g.DrawLine(p, cx - 120, y1, cx + 120, y1);
                g.DrawLine(p, cx - 120, y2, cx + 120, y2);
            }
        }
        float bw = 34, bh = h * 0.30f;
        Glow(g, cx, bh * 0.5f, 110, A(55, Accent));
        Glow(g, cx, h - bh * 0.5f, 110, A(55, Accent));
        using (LinearGradientBrush b = new LinearGradientBrush(new RectangleF(cx - bw / 2, -1, bw, bh + 2), A(30, Accent), A(235, Accent), LinearGradientMode.Vertical))
            g.FillRectangle(b, cx - bw / 2, 0, bw, bh);
        using (LinearGradientBrush b = new LinearGradientBrush(new RectangleF(cx - bw / 2, h - bh - 1, bw, bh + 2), A(235, Accent), A(30, Accent), LinearGradientMode.Vertical))
            g.FillRectangle(b, cx - bw / 2, h - bh, bw, bh);
        using (SolidBrush b = new SolidBrush(A(210, Mix(Accent, Color.White, 0.6f))))
        {
            g.FillRectangle(b, cx - 2, 0, 4, bh);
            g.FillRectangle(b, cx - 2, h - bh, 4, bh);
        }
        using (Pen p = new Pen(A(110, Accent), 2f))
        {
            float[] xs = { cx - bw / 2 - 9, cx + bw / 2 + 9 };
            foreach (float x in xs) { g.DrawLine(p, x, 0, x, bh * 0.9f); g.DrawLine(p, x, h - bh * 0.9f, x, h); }
        }
        float cw = Math.Min(w * 0.68f, 290), ch = Math.Min(h * 0.50f, 300);
        FillRR(g, cx - cw / 2, cy - ch / 2, cw, ch, 28, Color.FromArgb(24, 17, 13), Color.FromArgb(11, 8, 7), Color.FromArgb(78, 50, 34));
        Glow(g, cx, cy, ch * 0.55f, A(45, Accent));
        float[][] screws = { new float[] { cx - cw / 2 + 16, cy - ch / 2 + 16 }, new float[] { cx + cw / 2 - 16, cy - ch / 2 + 16 },
                             new float[] { cx - cw / 2 + 16, cy + ch / 2 - 16 }, new float[] { cx + cw / 2 - 16, cy + ch / 2 - 16 } };
        foreach (float[] s in screws)
            using (SolidBrush b = new SolidBrush(Color.FromArgb(52, 44, 40))) g.FillEllipse(b, s[0] - 4, s[1] - 4, 8, 8);
        if (RankTier >= 0) DrawRank(g, cx, cy + ch * 0.04f, Math.Min(cw / 2.7f, ch / 2.75f), RankTier, true, 400f);
        else Emblem(g, cx, cy, Math.Min(cw, ch) * 0.26f);
    }

    void Switches(Graphics g)
    {
        float w = Width, h = Height;
        float pw = Math.Min(w - 50, 270), ph = Math.Min(h - 30, 112), px = (w - pw) / 2, py = (h - ph) / 2;
        Rails(g, px, py, pw, ph);
        FillRR(g, px, py, pw, ph, 10, Color.FromArgb(36, 30, 27), Color.FromArgb(20, 16, 14), Color.FromArgb(58, 48, 42));
        int n = 5;
        float gap = 7, mw = (pw - 24 - gap * (n - 1)) / n, mh = ph - 24;
        int[] order = { 0, 1, 3, 2, 4 };
        for (int i = 0; i < n; i++)
        {
            bool lit = false;
            for (int k = 0; k < Value && k < n; k++) if (order[k] == i) lit = true;
            float mx = px + 12 + i * (mw + gap), my = py + 12;
            if (lit) Glow(g, mx + mw / 2, my + 12, mw * 0.8f, A(55, Accent));
            FillRR(g, mx, my, mw, mh, 4, Color.FromArgb(60, 52, 47), Color.FromArgb(30, 26, 24), lit ? A(170, Accent) : Color.FromArgb(72, 62, 56));
            using (Pen p = new Pen(lit ? Accent : Color.FromArgb(92, 82, 76), 2f)) g.DrawLine(p, mx + mw * 0.28f, my + 11, mx + mw * 0.72f, my + 11);
            float r = Math.Min(mw * 0.22f, 8);
            using (Pen p = new Pen(lit ? Color.FromArgb(110, 100, 94) : Color.FromArgb(232, 72, 72), 1.6f))
                g.DrawEllipse(p, mx + mw / 2 - r, my + mh - 15 - r, r * 2, r * 2);
        }
    }

    void Network(Graphics g)
    {
        float w = Width, h = Height;
        float pw = Math.Min(w - 50, 290), ph = Math.Min(h - 30, 118), px = (w - pw) / 2, py = (h - ph) / 2;
        Rails(g, px, py, pw, ph);
        FillRR(g, px, py, pw, ph, 10, Color.FromArgb(36, 30, 27), Color.FromArgb(18, 14, 12), Color.FromArgb(58, 48, 42));
        float rx = px + 16, rw = pw - 32, ry = py + 12, rh = ph * 0.36f, mid = px + pw / 2;
        for (float x = rx; x < rx + rw; x += 3)
        {
            float t = 1f - Math.Abs(x - mid) / (rw / 2);
            if (t < 0) t = 0;
            Color c = t > 0.45f ? A((int)(40 + 190 * t * t), Accent) : Color.FromArgb((int)(40 + 60 * t), 140, 120, 110);
            using (Pen p = new Pen(c, 1f)) g.DrawLine(p, x, ry + rh * (1 - t) * 0.45f, x, ry + rh);
        }
        int n = 5;
        float gap = 9, bw = (pw - 32 - gap * (n - 1)) / n, by = ry + rh + 10, bh = py + ph - 10 - by;
        for (int i = 0; i < n; i++)
        {
            float bx = px + 16 + i * (bw + gap);
            bool lit = i < Value;
            Color l1 = lit ? Accent : Color.FromArgb(62, 54, 50);
            Color l2 = lit ? Mix(Accent, Color.White, 0.5f) : Color.FromArgb(62, 54, 50);
            if (lit) Glow(g, bx + 8, by + 2, 10, A(120, Accent));
            using (SolidBrush b = new SolidBrush(l1)) g.FillRectangle(b, bx + 3, by, 9, 3);
            using (SolidBrush b = new SolidBrush(l2)) g.FillRectangle(b, bx + bw - 12, by, 9, 3);
            FillRR(g, bx, by + 8, bw, Math.Max(4, bh - 8), 3, Color.FromArgb(12, 10, 9), Color.FromArgb(6, 5, 4), Color.FromArgb(62, 52, 46));
            using (Pen p = new Pen(Color.FromArgb(76, 66, 60)))
                for (int k = 0; k < 6; k++) { float x = bx + 6 + k * (bw - 12) / 5; g.DrawLine(p, x, by + bh - 9, x, by + bh - 4); }
        }
    }

    void Fan(Graphics g)
    {
        float w = Width, h = Height, cx = w / 2, cy = h / 2, R = Math.Min(w, h) * 0.46f;
        for (int i = 0; i < 60; i++)
        {
            double a = Math.PI / 180.0 * (i * 6 - 90);
            bool hot = Active && i >= 36 && i <= 56;
            Color c = hot ? A(255 - (56 - i) * 9, Accent) : Color.FromArgb(58, 50, 46);
            using (Pen p = new Pen(c, 2f))
                g.DrawLine(p, cx + (float)(Math.Cos(a) * R * 0.86), cy + (float)(Math.Sin(a) * R * 0.86),
                              cx + (float)(Math.Cos(a) * R), cy + (float)(Math.Sin(a) * R));
        }
        float hr = R * 0.80f;
        using (LinearGradientBrush b = new LinearGradientBrush(new RectangleF(cx - hr, cy - hr - 1, hr * 2, hr * 2 + 2), Color.FromArgb(34, 28, 25), Color.FromArgb(12, 10, 9), LinearGradientMode.Vertical))
            g.FillEllipse(b, cx - hr, cy - hr, hr * 2, hr * 2);
        using (Pen p = new Pen(Color.FromArgb(74, 62, 56), 2f)) g.DrawEllipse(p, cx - hr, cy - hr, hr * 2, hr * 2);
        float ir = R * 0.70f;
        using (SolidBrush b = new SolidBrush(Color.FromArgb(9, 7, 6))) g.FillEllipse(b, cx - ir, cy - ir, ir * 2, ir * 2);
        if (Active) Glow(g, cx, cy, R * 0.55f, A(70, Accent));

        GraphicsState st = g.Save();
        g.TranslateTransform(cx, cy);
        g.RotateTransform(Angle);
        float r0 = R * 0.15f, r1 = R * 0.66f;
        for (int i = 0; i < 7; i++)
        {
            using (GraphicsPath p = new GraphicsPath())
            {
                p.AddBezier(r0, -r0 * 0.5f, r0 + (r1 - r0) * 0.35f, -r1 * 0.48f, r1 * 0.82f, -r1 * 0.34f, r1, -r1 * 0.04f);
                p.AddBezier(r1, -r1 * 0.04f, r1 * 0.72f, r1 * 0.06f, r0 + (r1 - r0) * 0.3f, r0 * 0.25f, r0, r0 * 0.4f);
                p.CloseFigure();
                Color c1 = Active ? Mix(Accent, Color.White, 0.3f) : Color.FromArgb(82, 72, 66);
                Color c2 = Active ? Mix(Accent, Color.Black, 0.4f) : Color.FromArgb(38, 33, 30);
                using (LinearGradientBrush b = new LinearGradientBrush(new PointF(r0, 0), new PointF(r1 + 1, 0), c1, c2)) g.FillPath(b, p);
            }
            g.RotateTransform(360f / 7);
        }
        g.Restore(st);
        float hub = R * 0.15f;
        using (SolidBrush b = new SolidBrush(Color.FromArgb(30, 22, 18))) g.FillEllipse(b, cx - hub, cy - hub, hub * 2, hub * 2);
        using (Pen p = new Pen(Active ? Accent : Color.FromArgb(90, 80, 74), 2f)) g.DrawEllipse(p, cx - hub, cy - hub, hub * 2, hub * 2);
    }

    void Wave(Graphics g)
    {
        float w = Width, h = Height;
        float fw = Math.Min(w - 40, 230), fh = Math.Min(h - 20, 140), fx = (w - fw) / 2, fy = (h - fh) / 2;
        Rails(g, fx, fy, fw, fh);
        FillRR(g, fx, fy, fw, fh, 12, Color.FromArgb(38, 32, 29), Color.FromArgb(20, 16, 14), Color.FromArgb(62, 52, 46));
        float[][] sc = { new float[] { fx + 11, fy + 11 }, new float[] { fx + fw - 11, fy + 11 }, new float[] { fx + 11, fy + fh - 11 }, new float[] { fx + fw - 11, fy + fh - 11 } };
        foreach (float[] s in sc)
        {
            using (SolidBrush b = new SolidBrush(Color.FromArgb(52, 46, 42))) g.FillEllipse(b, s[0] - 4, s[1] - 4, 8, 8);
            using (Pen p = new Pen(Color.FromArgb(86, 76, 70))) g.DrawEllipse(p, s[0] - 4, s[1] - 4, 8, 8);
        }
        float sx = fx + 24, sy = fy + 20, sw = fw - 48, sh = fh - 40;
        FillRR(g, sx, sy, sw, sh, 8, Color.FromArgb(6, 5, 4), Color.FromArgb(16, 11, 9), Color.FromArgb(52, 42, 36));
        using (Pen p = new Pen(Color.FromArgb(26, 255, 122, 26)))
        {
            for (int i = 1; i < 4; i++) g.DrawLine(p, sx + 4, sy + sh * i / 4, sx + sw - 4, sy + sh * i / 4);
        }
        if (Data != null && Data.Length > 1)
        {
            PointF[] pts = new PointF[Data.Length];
            for (int i = 0; i < Data.Length; i++)
            {
                float v = Math.Max(0, Math.Min(100, Data[i]));
                pts[i] = new PointF(sx + 6 + i * (sw - 12) / (Data.Length - 1), sy + sh - 6 - v / 100f * (sh - 12));
            }
            using (Pen p = new Pen(A(55, Accent), 5f)) { p.LineJoin = LineJoin.Round; g.DrawLines(p, pts); }
            using (Pen p = new Pen(Accent, 1.8f)) { p.LineJoin = LineJoin.Round; g.DrawLines(p, pts); }
        }
    }

    void Ram(Graphics g)
    {
        float w = Width, h = Height;
        float sw = Math.Min(w - 50, 230), sh = Math.Min(h - 40, 86), sx = (w - sw) / 2, sy = (h - sh) / 2;
        Rails(g, sx, sy, sw, sh);
        FillRR(g, sx, sy, sw, sh, 6, Color.FromArgb(46, 40, 37), Color.FromArgb(24, 20, 18), Color.FromArgb(74, 64, 58));
        using (Pen p = new Pen(Color.FromArgb(62, 54, 50))) g.DrawLine(p, sx + 8, sy + 8, sx + sw - 8, sy + 8);
        float top = sy + 14, bot = sy + sh - 20;
        for (int i = 0; i < 3; i++)
        {
            float bx = sx + sw * 0.26f + i * sw * 0.18f;
            Glow(g, bx + 16, (top + bot) / 2, 28, A(75, Accent));
            PointF[] poly = { new PointF(bx, top), new PointF(bx + 9, top), new PointF(bx + 32, bot), new PointF(bx + 23, bot) };
            using (LinearGradientBrush b = new LinearGradientBrush(new PointF(bx, top), new PointF(bx + 32, bot + 1), Mix(Accent, Color.White, 0.45f), Accent)) g.FillPolygon(b, poly);
        }
        float cy0 = sy + sh - 11, notch = sx + sw * 0.62f;
        using (SolidBrush b = new SolidBrush(Color.FromArgb(206, 162, 72)))
            for (float x = sx + 8; x < sx + sw - 10; x += 4)
            {
                if (Math.Abs(x - notch) < 5) continue;
                g.FillRectangle(b, x, cy0, 2.5f, 8);
            }
    }

    void Drive(Graphics g)
    {
        float w = Width, h = Height;
        float dw = Math.Min(w - 60, 240), dh = Math.Min(h - 50, 70), dx = (w - dw) / 2 + 6, dy = (h - dh) / 2;
        using (SolidBrush b = new SolidBrush(Color.FromArgb(206, 162, 72)))
            for (float y = dy + 9; y < dy + dh - 9; y += 5) g.FillRectangle(b, dx - 10, y, 11, 3);
        FillRR(g, dx, dy, dw, dh, 6, Color.FromArgb(44, 38, 35), Color.FromArgb(22, 18, 16), Color.FromArgb(74, 64, 58));
        float cw = (dw - 90) / 3;
        for (int i = 0; i < 3; i++)
        {
            float x0 = dx + 18 + i * (cw + 12);
            FillRR(g, x0, dy + 12, cw, dh - 24, 3, Color.FromArgb(18, 15, 13), Color.FromArgb(8, 7, 6), Color.FromArgb(62, 52, 46));
            using (Pen p = new Pen(A(90, Accent))) g.DrawLine(p, x0 + 6, dy + 20, x0 + cw * 0.5f, dy + 20);
        }
        float lx = dx + dw - 24, ly = dy + dh / 2;
        Glow(g, lx, ly, 20, A(Active ? 160 : 60, Accent));
        using (SolidBrush b = new SolidBrush(Active ? Accent : Color.FromArgb(90, 80, 74))) g.FillEllipse(b, lx - 4, ly - 4, 8, 8);
        using (SolidBrush b = new SolidBrush(Color.FromArgb(14, 11, 10))) g.FillEllipse(b, dx + dw - 8, ly - 7, 14, 14);
    }

    void Chip(Graphics g)
    {
        float w = Width, h = Height, cx = w / 2, cy = h / 2, S = Math.Min(Math.Min(w, h) - 44, 140);
        float x = cx - S / 2, y = cy - S / 2;
        Rails(g, x - 10, y, S + 20, S);
        using (SolidBrush b = new SolidBrush(Color.FromArgb(130, 108, 72)))
        {
            for (int i = 0; i < 9; i++)
            {
                float t = x + 16 + i * (S - 32) / 8, u = y + 16 + i * (S - 32) / 8;
                g.FillRectangle(b, t - 1.5f, y - 7, 3, 7);
                g.FillRectangle(b, t - 1.5f, y + S, 3, 7);
                g.FillRectangle(b, x - 7, u - 1.5f, 7, 3);
                g.FillRectangle(b, x + S, u - 1.5f, 7, 3);
            }
        }
        if (Active) Glow(g, cx, cy, S * 0.75f, A(55, Accent));
        FillRR(g, x, y, S, S, 14, Color.FromArgb(50, 43, 39), Color.FromArgb(24, 20, 18), Color.FromArgb(80, 68, 62));
        float[][] sc = { new float[] { x + 10, y + 10 }, new float[] { x + S - 10, y + 10 }, new float[] { x + 10, y + S - 10 }, new float[] { x + S - 10, y + S - 10 } };
        foreach (float[] q in sc) using (SolidBrush b = new SolidBrush(Color.FromArgb(70, 62, 56))) g.FillEllipse(b, q[0] - 3.5f, q[1] - 3.5f, 7, 7);
        Color bar = Active ? Accent : Color.FromArgb(76, 68, 62);
        using (Pen p = new Pen(bar, 2.5f))
        {
            p.DashPattern = new float[] { 1.2f, 1.2f };
            g.DrawLine(p, x + 15, y + 26, x + 15, y + S - 26);
            g.DrawLine(p, x + S - 15, y + 26, x + S - 15, y + S - 26);
        }
        float d = S * 0.58f;
        FillRR(g, cx - d / 2, cy - d / 2, d, d, 8, Color.FromArgb(32, 27, 25), Color.FromArgb(13, 11, 10), Color.FromArgb(66, 58, 52));
        if (!string.IsNullOrEmpty(Label))
        {
            using (Font f = new Font("Segoe UI", Math.Max(7f, d * 0.16f), FontStyle.Bold, GraphicsUnit.Pixel))
            using (StringFormat sf = new StringFormat())
            using (SolidBrush b = new SolidBrush(Active ? Color.FromArgb(240, 230, 220) : Color.FromArgb(150, 140, 130)))
            {
                sf.Alignment = StringAlignment.Center;
                sf.LineAlignment = StringAlignment.Center;
                g.TextRenderingHint = TextRenderingHint.AntiAlias;
                g.DrawString(Label, f, b, new RectangleF(cx - d / 2, cy - d / 2, d, d), sf);
            }
        }
    }

    void GlyphArt(Graphics g)
    {
        float w = Width, h = Height, cx = w / 2, cy = h / 2, R = Math.Min(w, h) * 0.36f;
        Glow(g, cx, cy, Math.Min(R * 1.8f, Math.Min(w, h) / 2f), A(55, Accent));
        using (GraphicsPath p = new GraphicsPath())
        {
            p.AddEllipse(cx - R, cy - R, 2 * R, 2 * R);
            using (LinearGradientBrush b = new LinearGradientBrush(new RectangleF(cx - R, cy - R - 1, 2 * R, 2 * R + 2), Mix(Color.FromArgb(18, 14, 12), Accent, 0.18f), Color.FromArgb(16, 12, 10), LinearGradientMode.Vertical))
                g.FillPath(b, p);
            using (Pen pen = new Pen(A(160, Accent), 1.5f)) g.DrawPath(pen, p);
        }
        using (Pen pen = new Pen(Color.FromArgb(76, 60, 50), 1f))
        {
            pen.DashPattern = new float[] { 2, 3 };
            float r2 = R * 0.80f;
            g.DrawEllipse(pen, cx - r2, cy - r2, r2 * 2, r2 * 2);
        }
        if (GlyphFont != null && !string.IsNullOrEmpty(Glyph))
            TextRenderer.DrawText(g, Glyph, GlyphFont, new Rectangle(0, 0, Width, Height), Accent,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        if (Width < 8 || Height < 8) return;
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        switch (Kind)
        {
            case "emblem":   Emblem(g, Width / 2f, Height / 2f, Math.Min(Width, Height) * 0.36f); break;
            case "hero":     Hero(g); break;
            case "switches": Switches(g); break;
            case "network":  Network(g); break;
            case "fan":      Fan(g); break;
            case "wave":     Wave(g); break;
            case "ram":      Ram(g); break;
            case "drive":    Drive(g); break;
            case "chip":     Chip(g); break;
            case "rank":
                {
                    float rr = Math.Min(Width / 2.7f, Height / 2.6f);
                    DrawRank(g, Width / 2f, Height / 2f + (Value == 6 ? rr * 0.14f : 0f), rr, Value, Active, Math.Min(Width, Height) / 2f);
                    break;
                }
            default:         GlyphArt(g); break;
        }
    }
}

public class SxSpark : Control
{
    public float[] Data = new float[0];
    public Color Line = Color.FromArgb(255, 122, 26);

    public SxSpark()
    {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                 ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent;
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        float w = Width - 2, h = Height - 4;
        if (Data == null || Data.Length < 2)
        {
            using (Pen p = new Pen(Line, 1.6f)) g.DrawLine(p, 1, h, w, h);
            return;
        }
        PointF[] pts = new PointF[Data.Length];
        for (int i = 0; i < Data.Length; i++)
        {
            float v = Math.Max(0, Math.Min(100, Data[i]));
            pts[i] = new PointF(1 + i * w / (Data.Length - 1), 2 + h - v / 100f * h);
        }
        using (GraphicsPath p = new GraphicsPath())
        {
            p.AddLines(pts);
            p.AddLine(pts[pts.Length - 1], new PointF(pts[pts.Length - 1].X, Height));
            p.AddLine(new PointF(pts[pts.Length - 1].X, Height), new PointF(1, Height));
            p.CloseFigure();
            using (LinearGradientBrush b = new LinearGradientBrush(new RectangleF(0, -1, Width, Height + 2), Color.FromArgb(70, Line), Color.FromArgb(0, Line), LinearGradientMode.Vertical))
                g.FillPath(b, p);
        }
        using (Pen p = new Pen(Line, 1.8f)) { p.LineJoin = LineJoin.Round; g.DrawLines(p, pts); }
    }
}

public static class SxNative
{
    [DllImport("user32.dll", SetLastError = true)] static extern bool SystemParametersInfo(uint action, uint param, int[] vparam, uint winIni);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageTimeout(IntPtr h, uint msg, UIntPtr w, string l, uint flags, uint timeout, out UIntPtr result);
    [DllImport("shell32.dll")] static extern void SHChangeNotify(int e, uint f, IntPtr a, IntPtr b);

    public static bool SetMouseAccel(bool on)
    {
        int[] v = on ? new int[] { 6, 10, 1 } : new int[] { 0, 0, 0 };
        return SystemParametersInfo(0x0004, 0, v, 3);
    }
    public static void Broadcast(string area)
    {
        UIntPtr r;
        SendMessageTimeout((IntPtr)0xffff, 0x001A, UIntPtr.Zero, area, 0x0002, 1000, out r);
    }
    public static void RefreshShell() { SHChangeNotify(0x08000000, 0x1000, IntPtr.Zero, IntPtr.Zero); }
}

public class SxForm : Form
{
    [DllImport("user32.dll")] static extern bool ReleaseCapture();
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int msg, int w, int l);
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int val, int size);

    public SxForm()
    {
        DoubleBuffered = true;
        FormBorderStyle = FormBorderStyle.None;
        SetStyle(ControlStyles.ResizeRedraw, true);
    }

    protected override CreateParams CreateParams
    {
        get
        {
            CreateParams cp = base.CreateParams;
            cp.Style |= 0x20000;
            cp.ClassStyle |= 0x20000;
            return cp;
        }
    }

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        try { int v = 2; DwmSetWindowAttribute(Handle, 33, ref v, 4); } catch { }
    }

    public void Drag() { ReleaseCapture(); SendMessage(Handle, 0xA1, 2, 0); }

    public static Color BaseColor = Color.FromArgb(13, 10, 9);
    public static Color GlowColor = Color.FromArgb(255, 110, 20);
    public static Color EdgeColor = Color.FromArgb(58, 42, 33);
    public static bool GlowOn = true;

    static void Glow(Graphics g, RectangleF r, Color c)
    {
        using (GraphicsPath path = new GraphicsPath())
        {
            path.AddEllipse(r);
            using (PathGradientBrush br = new PathGradientBrush(path))
            {
                br.CenterColor = c;
                br.SurroundColors = new Color[] { Color.FromArgb(0, c) };
                g.FillPath(br, path);
            }
        }
    }

    protected override void OnPaintBackground(PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        using (SolidBrush b = new SolidBrush(BaseColor)) g.FillRectangle(b, ClientRectangle);
        if (GlowOn)
        {
            Glow(g, new RectangleF(Width * 0.10f, -Height * 0.55f, Width * 0.75f, Height * 1.0f), Color.FromArgb(30, GlowColor));
            Glow(g, new RectangleF(Width * 0.55f, Height * 0.45f, Width * 0.70f, Height * 0.95f), Color.FromArgb(36, GlowColor));
        }
        using (Pen p = new Pen(EdgeColor)) g.DrawRectangle(p, 0, 0, Width - 1, Height - 1);
    }
}
"@
if (-not ([System.Management.Automation.PSTypeName]'SxBox').Type) {
    Add-Type -TypeDefinition $cs -ReferencedAssemblies System.Windows.Forms, System.Drawing
}

# ---------------------------------------------------------------- logo (embedded PNG)
$LogoPng = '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'
$script:AppIcon = $null
try {
    $ms = New-Object IO.MemoryStream(, [Convert]::FromBase64String($LogoPng))
    $img = [Drawing.Image]::FromStream($ms)
    [SxArt]::Logo = New-Object Drawing.Bitmap($img)
    $img.Dispose(); $ms.Dispose()
    # square taskbar / Alt-Tab icon
    $sq = New-Object Drawing.Bitmap(64, 64)
    $gx = [Drawing.Graphics]::FromImage($sq)
    $gx.SmoothingMode     = 'AntiAlias'
    $gx.InterpolationMode = 'HighQualityBicubic'
    $gx.Clear([Drawing.Color]::Transparent)
    $bgPath = [SxBox]::RoundRect((New-Object Drawing.RectangleF(0, 0, 63, 63)), 14)
    $gx.FillPath((New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(14, 11, 10))), $bgPath)
    $lw = 54; $lh = [int]($lw * [SxArt]::Logo.Height / [SxArt]::Logo.Width)
    $gx.DrawImage([SxArt]::Logo, (New-Object Drawing.Rectangle(5, [int]((64 - $lh) / 2), $lw, $lh)))
    $gx.Dispose()
    $script:AppIcon = [Drawing.Icon]::FromHandle($sq.GetHicon())
} catch {}

# ---------------------------------------------------------------- theme
function RGB([int]$r, [int]$g, [int]$b, [int]$a = 255) { [Drawing.Color]::FromArgb($a, $r, $g, $b) }
function G([int]$code) { [string][char]$code }

# ---------------------------------------------------------------- theme (accent + background), saved in state.json
function Hex([string]$h) { [Drawing.Color]::FromArgb([Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16)) }
function Mix-Color($a, $b, [double]$t) { [Drawing.Color]::FromArgb([int]($a.R + ($b.R - $a.R) * $t), [int]($a.G + ($b.G - $a.G) * $t), [int]($a.B + ($b.B - $a.B) * $t)) }
function With-Alpha($c, [int]$alpha) { [Drawing.Color]::FromArgb($alpha, $c.R, $c.G, $c.B) }

$Accents = [ordered]@{ Ember = 'FF7A1A'; Crimson = 'FF3B4E'; Rose = 'FF4FA3'; Violet = '9B6BFF'; Azure = '3D8BFF'; Cyan = '22D3EE'; Mint = '2EE59D'; Gold = 'FFC53D'; Ice = 'DDE7F0' }
$Palettes = @{
    Ember    = @{ Base = (RGB 13 10 9);  CardTop = (RGB 25 19 16); CardBottom = (RGB 16 12 11); CardBorder = (RGB 50 39 33); BtnFill = (RGB 34 27 23); BtnBorder = (RGB 58 46 40)
                  BtnHover = (RGB 48 37 30); Sidebar = (RGB 15 11 10 235); Line = (RGB 40 32 28); RowFill = (RGB 20 15 13 220); RowBorder = (RGB 44 35 30)
                  Text = (RGB 238 232 226); Muted = (RGB 150 138 128); Panel = (RGB 22 17 14); Deep = (RGB 14 11 10); DeepBorder = (RGB 46 37 32); Track = (RGB 40 31 26); Edge = (RGB 58 42 33) }
    Midnight = @{ Base = (RGB 9 10 15);  CardTop = (RGB 19 21 30); CardBottom = (RGB 12 13 19); CardBorder = (RGB 36 40 56); BtnFill = (RGB 26 29 40); BtnBorder = (RGB 48 52 70)
                  BtnHover = (RGB 36 40 55); Sidebar = (RGB 11 12 18 235); Line = (RGB 32 35 48); RowFill = (RGB 16 18 26 220); RowBorder = (RGB 36 40 54)
                  Text = (RGB 232 234 242); Muted = (RGB 140 146 165); Panel = (RGB 16 18 26); Deep = (RGB 10 11 16); DeepBorder = (RGB 40 44 60); Track = (RGB 34 37 50); Edge = (RGB 40 44 60) }
    Graphite = @{ Base = (RGB 14 14 15); CardTop = (RGB 26 26 28); CardBottom = (RGB 17 17 18); CardBorder = (RGB 46 46 50); BtnFill = (RGB 34 34 37); BtnBorder = (RGB 58 58 62)
                  BtnHover = (RGB 46 46 50); Sidebar = (RGB 16 16 17 235); Line = (RGB 40 40 44); RowFill = (RGB 21 21 23 220); RowBorder = (RGB 44 44 48)
                  Text = (RGB 236 236 238); Muted = (RGB 148 148 152); Panel = (RGB 20 20 22); Deep = (RGB 13 13 14); DeepBorder = (RGB 48 48 52); Track = (RGB 40 40 44); Edge = (RGB 52 52 56) }
}
$BgDesc = @{ Ember = 'Warm charcoal'; Midnight = 'Deep blue-black'; Graphite = 'Neutral grey' }

$ThemePref = @{ Accent = 'FF7A1A'; Bg = 'Ember'; Glow = $true }
try {
    $tsf = Join-Path $env:LOCALAPPDATA 'SYNTAX\state.json'
    if (Test-Path -LiteralPath $tsf) {
        $tj = (Get-Content -LiteralPath $tsf -Raw | ConvertFrom-Json).Theme
        if ($tj) {
            if ($tj.Accent -match '^[0-9A-Fa-f]{6}$') { $ThemePref.Accent = [string]$tj.Accent }
            if ($tj.Bg -and $Palettes.ContainsKey([string]$tj.Bg)) { $ThemePref.Bg = [string]$tj.Bg }
            if ($null -ne $tj.Glow) { $ThemePref.Glow = [bool]$tj.Glow }
        }
    }
} catch {}

$pal = $Palettes[$ThemePref.Bg]
$acc = Hex $ThemePref.Accent
$accLum = 0.2126 * $acc.R + 0.7152 * $acc.G + 0.0722 * $acc.B
$Clr = @{
    Orange      = $acc
    Orange2     = Mix-Color $acc (RGB 0 0 0) 0.18
    OrangeHi    = Mix-Color $acc (RGB 255 255 255) 0.22
    OrangeSoft  = With-Alpha $acc 38
    OnOrange    = $(if ($accLum -gt 110) { RGB 22 14 10 } else { RGB 255 255 255 })
    OrangeLine  = With-Alpha $acc 170
    Text        = $pal.Text
    Muted       = $pal.Muted
    CardTop     = $pal.CardTop
    CardBottom  = $pal.CardBottom
    HotTop      = Mix-Color $pal.CardTop $acc 0.16
    CardBorder  = $pal.CardBorder
    IconFill    = Mix-Color $pal.Base $acc 0.15
    IconBorder  = With-Alpha $acc 140
    BtnFill     = $pal.BtnFill
    BtnBorder   = $pal.BtnBorder
    BtnHover    = $pal.BtnHover
    Sidebar     = $pal.Sidebar
    Line        = $pal.Line
    NavHover    = With-Alpha $acc 26
    NavSel      = Mix-Color $pal.Base $acc 0.13
    RowFill     = $pal.RowFill
    RowBorder   = $pal.RowBorder
    CloseHover  = RGB 196 43 28
    Panel       = $pal.Panel
    Deep        = $pal.Deep
    DeepBorder  = $pal.DeepBorder
    Track       = $pal.Track
    Base        = $pal.Base
}
[SxForm]::BaseColor = $pal.Base
[SxForm]::GlowColor = $acc
[SxForm]::EdgeColor = $pal.Edge
[SxForm]::GlowOn    = [bool]$ThemePref.Glow

# ---------------------------------------------------------------- ranks
$Ranks = @(
    @{ Name = 'Bronze';   Min = 0;   Color = (RGB 222 150 92) },
    @{ Name = 'Silver';   Min = 400; Color = (RGB 205 212 224) },
    @{ Name = 'Gold';     Min = 550; Color = (RGB 255 205 70) },
    @{ Name = 'Platinum'; Min = 700; Color = (RGB 110 222 215) },
    @{ Name = 'Emerald';  Min = 800; Color = (RGB 70 222 128) },
    @{ Name = 'Diamond';  Min = 880; Color = (RGB 125 172 255) },
    @{ Name = 'Champion'; Min = 950; Color = (RGB 255 96 112) }
)
function Get-RankIndex([int]$score) {
    $ri = 0
    for ($k = 0; $k -lt $Ranks.Count; $k++) { if ($score -ge $Ranks[$k].Min) { $ri = $k } }
    return $ri
}

$Kinds = @{
    ok   = @{ Fill = (RGB 14 40 24);  Border = (RGB 40 140 80);  Fore = (RGB 90 225 140) }
    warn = @{ Fill = (RGB 48 28 10);  Border = (RGB 200 110 30); Fore = (RGB 255 160 70) }
    bad  = @{ Fill = (RGB 50 16 18);  Border = (RGB 170 50 60);  Fore = (RGB 255 110 120) }
    info = @{ Fill = (RGB 28 24 22);  Border = (RGB 80 70 62);   Fore = (RGB 190 180 170) }
}
$TagKind = @{ DONE = 'ok'; WARN = 'bad'; INFO = 'warn' }

$Fnt = @{
    Word      = New-Object Drawing.Font("Segoe UI", 15, [Drawing.FontStyle]::Bold)
    H1        = New-Object Drawing.Font("Segoe UI Semibold", 15)
    H2        = New-Object Drawing.Font("Segoe UI Semibold", 11.5)
    Tile      = New-Object Drawing.Font("Segoe UI Semibold", 11)
    Sub       = New-Object Drawing.Font("Segoe UI", 9.5)
    Score     = New-Object Drawing.Font("Segoe UI", 22, [Drawing.FontStyle]::Bold)
    Value     = New-Object Drawing.Font("Segoe UI Semibold", 13)
    Nav       = New-Object Drawing.Font("Segoe UI Semibold", 10)
    Btn       = New-Object Drawing.Font("Segoe UI Semibold", 9.5)
    BtnBig    = New-Object Drawing.Font("Segoe UI", 11, [Drawing.FontStyle]::Bold)
    Row       = New-Object Drawing.Font("Segoe UI Semibold", 9.5)
    Mono      = New-Object Drawing.Font("Consolas", 8.5)
    MonoXs    = New-Object Drawing.Font("Consolas", 7.5, [Drawing.FontStyle]::Bold)
    Badge     = New-Object Drawing.Font("Consolas", 7.5, [Drawing.FontStyle]::Bold)
    Icon      = New-Object Drawing.Font("Segoe MDL2 Assets", 11)
    IconHuge  = New-Object Drawing.Font("Segoe MDL2 Assets", 26)
    IconSm    = New-Object Drawing.Font("Segoe MDL2 Assets", 8.5)
    Field     = New-Object Drawing.Font("Segoe UI", 10.5)
    Welcome   = New-Object Drawing.Font("Segoe UI", 20, [Drawing.FontStyle]::Bold)
    Link      = New-Object Drawing.Font("Segoe UI Semibold", 9)
}

# ---------------------------------------------------------------- state
$LogDir    = Join-Path $env:LOCALAPPDATA "SYNTAX"
$LogFile   = Join-Path $LogDir "syntax.log"
$StateFile = Join-Path $LogDir "state.json"
New-Item -ItemType Directory -Path $LogDir -Force -ErrorAction SilentlyContinue | Out-Null

$script:State = @{ LastBoost = $null; LastCleanup = $null; Tune = $null; Version = $null; AutoUpdate = $true; Theme = $ThemePref; Resume = $null; Rank = $null }
try {
    if (Test-Path -LiteralPath $StateFile) {
        $j = Get-Content -LiteralPath $StateFile -Raw | ConvertFrom-Json
        if ($j.LastBoost)   { $script:State.LastBoost   = [datetime]$j.LastBoost }
        if ($j.LastCleanup) { $script:State.LastCleanup = [datetime]$j.LastCleanup }
        if ($j.Version) { $script:State.Version = [string]$j.Version }
        if ($null -ne $j.AutoUpdate) { $script:State.AutoUpdate = [bool]$j.AutoUpdate }
        if ($null -ne $j.Rank) { $script:State.Rank = [int]$j.Rank }
        if ($j.Resume -and $j.Resume.User) { $script:State.Resume = @{ User = [string]$j.Resume.User; At = [string]$j.Resume.At } }
        if ($j.Tune) { $tb = @{}; foreach ($pr in $j.Tune.PSObject.Properties) { $tb[$pr.Name] = $pr.Value }; $script:State.Tune = $tb }
    }
} catch {}

$script:TotalFreed    = [int64]0
$script:Busy          = $false
$script:InQuick       = $false
$script:CurrentPage   = 'Home'
$script:ActionButtons = New-Object System.Collections.ArrayList
$script:NavItems      = New-Object System.Collections.ArrayList
$script:Activity      = New-Object System.Collections.ArrayList
$script:ActPanel      = $null
$script:ActMax        = 5
$script:Unseen        = 0
$script:Live          = @{}
$script:LastRun       = @{}
$script:Scan          = $null
$script:HW            = [ordered]@{}
$script:SysMedia      = 'DRIVE'
$script:RamSize       = 0
$script:RamSpeed      = $null
$script:CpuHist       = New-Object 'System.Collections.Generic.List[float]'
$script:RamHist       = New-Object 'System.Collections.Generic.List[float]'
$script:CpuNow        = 0
$script:Pc            = @{}
$script:OcTools       = @{}
$script:Launchers     = @{}
$script:Stab          = $null
$script:UpdErr        = $null
$script:PendingTheme  = $null
$script:Toast         = $null
$script:CrashDlg      = $null
$script:MemNow        = 0

# ---------------------------------------------------------------- helpers
function Format-Size([double]$bytes) {
    if ($bytes -ge 1GB) { return "{0:N2} GB" -f ($bytes / 1GB) }
    if ($bytes -ge 1MB) { return "{0:N1} MB" -f ($bytes / 1MB) }
    if ($bytes -ge 1KB) { return "{0:N0} KB" -f ($bytes / 1KB) }
    return "{0:N0} B" -f $bytes
}

function Format-Ago($dt) {
    if (-not $dt) { return 'Never' }
    $s = (Get-Date) - $dt
    if ($s.TotalMinutes -lt 1) { return 'Just now' }
    if ($s.TotalMinutes -lt 60) { return "{0} min ago" -f [int]$s.TotalMinutes }
    if ($s.TotalHours -lt 24) { return "{0} h ago" -f [int]$s.TotalHours }
    if ($s.Days -eq 1) { return 'Yesterday' }
    return "{0} days ago" -f $s.Days
}

function Pump { [System.Windows.Forms.Application]::DoEvents() }

function Dump-Errors {
    # event-handler errors never reach a visible console, so copy real ones into the log
    $noise = 'No events were found|Cannot find path|does not exist at path|Property .* does not exist|Cannot find a process|No MSFT_|not find any|ObjectNotFound|NoMatchingEventsFound|cannot be found'
    $items = @($Error)
    [array]::Reverse($items)
    $n = 0
    foreach ($er in $items) {
        $msg = "$er"
        if (-not $msg -or $msg -match $noise) { continue }
        $line = $null
        try { $line = $er.InvocationInfo.ScriptLineNumber } catch {}
        Add-Content -LiteralPath $LogFile -Value ("{0}  ERROR (line {1}): {2}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $line, $msg) -Encoding UTF8 -ErrorAction SilentlyContinue
        $n++
        if ($n -ge 40) { break }
    }
    $Error.Clear()
}

function Write-FileLog([string]$line) {
    Add-Content -LiteralPath $LogFile -Value ("{0}  {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $line) -Encoding UTF8 -ErrorAction SilentlyContinue
}

function Save-State {
    try {
        $o = @{
            LastBoost   = $(if ($script:State.LastBoost)   { $script:State.LastBoost.ToString('o') }   else { $null })
            LastCleanup = $(if ($script:State.LastCleanup) { $script:State.LastCleanup.ToString('o') } else { $null })
            Tune        = $script:State.Tune
            Version     = $script:State.Version
            AutoUpdate  = $script:State.AutoUpdate
            Theme       = $script:State.Theme
            Resume      = $script:State.Resume
            Rank        = $script:State.Rank
        }
        $o | ConvertTo-Json | Set-Content -LiteralPath $StateFile -Encoding UTF8
    } catch {}
}

function Get-FolderSize([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return [int64]0 }
    $sum = (Get-ChildItem -LiteralPath $path -Recurse -Force -File -ErrorAction SilentlyContinue |
            Measure-Object -Property Length -Sum).Sum
    if ($sum) { return [int64]$sum } else { return [int64]0 }
}

function Clear-FolderContents([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return [int64]0 }
    $before = Get-FolderSize $path
    Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue | ForEach-Object {
        Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
        Pump
    }
    $freed = $before - (Get-FolderSize $path)
    if ($freed -lt 0) { $freed = 0 }
    return [int64]$freed
}

function Wait-JobResponsive($job) {
    while ($job.State -eq 'Running' -or $job.State -eq 'NotStarted') {
        Start-Sleep -Milliseconds 100
        Pump
    }
    $out = Receive-Job $job -ErrorAction SilentlyContinue
    Remove-Job $job -Force
    return $out
}

function Set-LastRun([string]$key, [string]$value) { $script:LastRun[$key] = "{0} · {1}" -f (Get-Date -Format "HH:mm"), $value }
function Get-LastRun([string]$key) { if ($script:LastRun.ContainsKey($key)) { $script:LastRun[$key] } else { "Not run yet" } }

function Mark-Cleanup { $script:State.LastCleanup = Get-Date; Save-State }

function Get-PowerPlan {
    $s = (powercfg /getactivescheme) -join " "
    $guid = if ($s -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') { $Matches[1] } else { $null }
    $name = if ($s -match '\(([^)]+)\)') { $Matches[1] } else { "Unknown" }
    return @{ Guid = $guid; Name = $name; High = ($s -match '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'); Balanced = ($s -match '381b4222-f694-41f0-9685-ff5bb260df2e') }
}

# ---------------------------------------------------------------- tuning settings (all reversible)
$GfxKey  = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'
$GameKey = 'HKCU:\Software\Microsoft\GameBar'

function Get-BoostMode {
    # CPU turbo boost policy on AC power: 0 off, 1 normal, 2 aggressive, 3-6 efficient variants. -1 = unavailable
    try {
        $out = (powercfg /query scheme_current sub_processor PERFBOOSTMODE) -join "`n"
        $hex = [regex]::Matches($out, '0x([0-9a-fA-F]{8})')
        if ($hex.Count -ge 2) { return [Convert]::ToInt32($hex[$hex.Count - 2].Groups[1].Value, 16) }
    } catch {}
    return -1
}

function Set-BoostMode([int]$v) {
    powercfg /setacvalueindex scheme_current sub_processor PERFBOOSTMODE $v | Out-Null
    $ok = ($LASTEXITCODE -eq 0)
    powercfg /setactive scheme_current | Out-Null
    return $ok
}

function Get-Hags {
    # Hardware-accelerated GPU scheduling: 2 on, 1 off, 0 not set (Windows default)
    try { return [int](Get-ItemProperty -Path $GfxKey -Name HwSchMode -ErrorAction Stop).HwSchMode } catch { return 0 }
}

function Set-Hags([int]$v) {
    if ($v -le 0) { Remove-ItemProperty -Path $GfxKey -Name HwSchMode -ErrorAction SilentlyContinue }
    else { New-ItemProperty -Path $GfxKey -Name HwSchMode -Value $v -PropertyType DWord -Force | Out-Null }
}

function Get-GameMode {
    # 1 on, 0 off, -1 not set (Windows default = on)
    try { return [int](Get-ItemProperty -Path $GameKey -Name AutoGameModeEnabled -ErrorAction Stop).AutoGameModeEnabled } catch { return -1 }
}

function Set-GameMode([int]$v) {
    if ($v -lt 0) { Remove-ItemProperty -Path $GameKey -Name AutoGameModeEnabled -ErrorAction SilentlyContinue; return }
    if (-not (Test-Path $GameKey)) { New-Item -Path $GameKey -Force | Out-Null }
    New-ItemProperty -Path $GameKey -Name AutoGameModeEnabled -Value $v -PropertyType DWord -Force | Out-Null
}

function Get-PcProfile {
    $pc = @{}
    $bat = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
    $ch  = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue).ChassisTypes)
    $pc.Laptop = ($bat.Count -gt 0) -or (@($ch | Where-Object { $_ -in 8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32 }).Count -gt 0)
    $pc.OnAC   = (-not $pc.Laptop) -or ([Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus -eq 'Online')
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $pc.CpuVendor = if ($cpu.Manufacturer -match 'Intel') { 'Intel' } elseif ($cpu.Manufacturer -match 'AMD') { 'AMD' } else { 'CPU' }
    $pc.Cores   = [int]$cpu.NumberOfCores
    $pc.Threads = [int]$cpu.NumberOfLogicalProcessors
    $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
    $igpu = 'Radeon\(TM\) Graphics$|Radeon Graphics$|Vega \d+ Graphics|Arc\(TM\) Graphics$'
    $dg = $gpus | Where-Object { $_.Name -match 'NVIDIA|Radeon|AMD|Arc' -and $_.Name -notmatch $igpu } | Select-Object -First 1
    $pc.DedicatedGpu = [bool]$dg
    $gp = if ($dg) { $dg } else { $gpus | Where-Object { $_.Name -notmatch 'Microsoft|Virtual|Remote|Basic' } | Select-Object -First 1 }
    $pc.GpuName   = if ($gp) { [string]$gp.Name } else { '' }
    $pc.GpuVendor = if ($pc.GpuName -match 'NVIDIA') { 'NVIDIA' } elseif ($pc.GpuName -match 'AMD|Radeon') { 'AMD' } elseif ($pc.GpuName -match 'Intel|Arc') { 'INTEL' } else { 'GPU' }
    $pc.Build = [int](Get-CimInstance Win32_OperatingSystem).BuildNumber
    $pc.RamGB = $script:RamSize
    $pc.Ssd   = ($script:SysMedia -eq 'SSD')
    return $pc
}

function Find-Launchers {
    $found = @{}
    $roots = @("$env:ProgramData\Microsoft\Windows\Start Menu\Programs", "$env:APPDATA\Microsoft\Windows\Start Menu\Programs")
    $pat   = '^(Steam|Epic Games Launcher|Battle\.net|EA|EA app|Riot Client|Ubisoft Connect|GOG GALAXY|GOG Galaxy|Rockstar Games Launcher|Xbox|Minecraft Launcher)$'
    foreach ($r in $roots) {
        if (-not (Test-Path -LiteralPath $r)) { continue }
        Get-ChildItem -LiteralPath $r -Recurse -Filter *.lnk -ErrorAction SilentlyContinue |
            Where-Object { $_.BaseName -match $pat } |
            ForEach-Object { if (-not $found.ContainsKey($_.BaseName)) { $found[$_.BaseName] = $_.FullName } }
    }
    return $found
}

function Show-ShortcutMenu($tools, [string]$what) {
    $menu = New-Object Windows.Forms.ContextMenuStrip
    foreach ($k in ($tools.Keys | Sort-Object)) {
        $it = $menu.Items.Add($k)
        $it.Tag = $tools[$k]
        $it.Add_Click({ param($s, $e) Start-Process -FilePath $s.Tag; Add-Activity 'INFO' "Opened $($s.Text)" "Launched from the SYNTAX $what list" })
    }
    $menu.Show([Windows.Forms.Cursor]::Position)
}

function Find-OcTools {
    $found = @{}
    $roots = @("$env:ProgramData\Microsoft\Windows\Start Menu\Programs", "$env:APPDATA\Microsoft\Windows\Start Menu\Programs")
    $pat   = 'MSI Afterburner|Ryzen Master|Extreme Tuning|AMD Software|NVIDIA App|GeForce Experience|Precision X1|GPU Tweak'
    foreach ($r in $roots) {
        if (-not (Test-Path -LiteralPath $r)) { continue }
        Get-ChildItem -LiteralPath $r -Recurse -Filter *.lnk -ErrorAction SilentlyContinue |
            Where-Object { $_.BaseName -match $pat -and $_.BaseName -notmatch 'uninstall|help|readme|manual' } |
            ForEach-Object { if (-not $found.ContainsKey($_.BaseName)) { $found[$_.BaseName] = $_.FullName } }
    }
    return $found
}

function Get-TunePlan {
    $pc = $script:Pc; $s = $script:Scan
    $plan = New-Object System.Collections.ArrayList
    $add = { param($id, $title, $apply, $why, $tip = $false) [void]$plan.Add(@{ Id = $id; Title = $title; Apply = [bool]$apply; Why = $why; Tip = [bool]$tip }) }

    & $add 'restore' 'Create a restore point' $true 'Safety net - everything can be rolled back'

    $junk = if ($s) { $s.Temp + $s.Update } else { 0 }
    if ($junk -gt 50MB) { & $add 'junk' 'Clean temp files & update cache' $true "$(Format-Size $junk) of junk found" }
    else { & $add 'junk' 'Clean temp files & update cache' $false 'Already clean' }

    $pp = Get-PowerPlan
    if ($pc.Laptop)   { & $add 'power' 'High Performance power plan' $false 'Laptop - keeping Balanced for battery life and heat' }
    elseif ($pp.High) { & $add 'power' 'High Performance power plan' $false 'Already active' }
    elseif (((powercfg /list) -join " ") -match '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c') { & $add 'power' 'High Performance power plan' $true 'Desktop - keeps the CPU ready at full speed' }
    else { & $add 'power' 'High Performance power plan' $false 'Not available on this PC' }

    $bm = Get-BoostMode
    if ($pc.Laptop)     { & $add 'boost' 'Max CPU turbo boost' $false 'Laptop - avoids extra heat and fan noise' }
    elseif ($bm -lt 0)  { & $add 'boost' 'Max CPU turbo boost' $false 'Setting not available on this PC' }
    elseif ($bm -eq 2)  { & $add 'boost' 'Max CPU turbo boost' $false 'Already at max' }
    else                { & $add 'boost' 'Max CPU turbo boost' $true "$($pc.Cores)-core $($pc.CpuVendor) CPU - boosts harder under load" }

    if ((Get-GameMode) -eq 0) { & $add 'game' 'Turn on Game Mode' $true 'Windows prioritises the game in focus' }
    else { & $add 'game' 'Game Mode' $false 'Already on' }

    $hg = Get-Hags
    if (-not $pc.DedicatedGpu)   { & $add 'hags' 'GPU hardware scheduling' $false 'Needs a dedicated graphics card' }
    elseif ($pc.Build -lt 19041) { & $add 'hags' 'GPU hardware scheduling' $false 'Needs Windows 10 2004 or newer' }
    elseif ($hg -eq 2)           { & $add 'hags' 'GPU hardware scheduling' $false 'Already on' }
    else                         { & $add 'hags' 'GPU hardware scheduling' $true "$($pc.GpuVendor) GPU - lower latency · applies after restart" }

    if ($pc.Ssd) { & $add 'trim' 'Trim system SSD' $true 'Keeps SSD writes fast' }
    else         { & $add 'trim' 'Defragment hard drive' $false 'Can take hours - run it from Tools when convenient' }

    & $add 'dns' 'Flush DNS cache' $true 'Clears stale website lookups'

    if ($s -and $s.Startup -gt 8) { & $add 'tip' 'Review startup apps' $false "$($s.Startup) apps launch at sign-in - see Tools > Startup" $true }
    if ($s -and $s.UpDays -ge 3)  { & $add 'tip' 'Restart your PC' $false "Running for $($s.UpDays) days" $true }
    return $plan
}

function Get-HardwareInfo {
    $info = [ordered]@{}
    try {
        $bb = Get-CimInstance Win32_BaseBoard | Select-Object -First 1
        $info['Motherboard'] = ("{0} {1}" -f $bb.Manufacturer, $bb.Product).Trim()
    } catch { $info['Motherboard'] = 'Unknown' }
    try { $info['CPU'] = ((Get-CimInstance Win32_Processor | Select-Object -First 1).Name -replace '\s+', ' ').Trim() } catch { $info['CPU'] = 'Unknown' }
    try {
        $gpus = @(Get-CimInstance Win32_VideoController)
        $gpu  = $gpus | Where-Object { $_.Name -notmatch 'Microsoft|Virtual|Remote|Basic' } | Select-Object -First 1
        if (-not $gpu) { $gpu = $gpus | Select-Object -First 1 }
        $info['GPU'] = if ($gpu) { $gpu.Name } else { 'Unknown' }
    } catch { $info['GPU'] = 'Unknown' }
    try {
        $mods  = @(Get-CimInstance Win32_PhysicalMemory)
        $total = ($mods | Measure-Object -Property Capacity -Sum).Sum
        $speed = ($mods | ForEach-Object { if ($_.ConfiguredClockSpeed) { $_.ConfiguredClockSpeed } else { $_.Speed } } | Measure-Object -Maximum).Maximum
        $script:RamSize  = [int][math]::Round($total / 1GB)
        $script:RamSpeed = $speed
        $each = if ($mods.Count) { [int][math]::Round($mods[0].Capacity / 1GB) } else { 0 }
        $sp   = if ($speed) { " · $speed MT/s" } else { "" }
        $info['RAM'] = "{0} GB ({1}×{2} GB){3}" -f $script:RamSize, $mods.Count, $each, $sp
    } catch { $info['RAM'] = 'Unknown' }
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $info['Windows'] = "{0} · build {1}" -f ($os.Caption -replace '^Microsoft\s+', ''), $os.BuildNumber
    } catch { $info['Windows'] = 'Unknown' }
    try {
        $part = Get-Partition -DriveLetter ($env:SystemDrive.Substring(0, 1)) -ErrorAction Stop
        $disk = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq "$($part.DiskNumber)" } | Select-Object -First 1
        if ($disk -and "$($disk.MediaType)" -match 'SSD|HDD') { $script:SysMedia = "$($disk.MediaType)".ToUpper() }
    } catch {}
    return $info
}

# ---------------------------------------------------------------- scan + score
function Invoke-Scan {
    Set-Status 'Scanning system...'
    $job = Start-Job -ScriptBlock {
        function Size($p) {
            if (-not (Test-Path -LiteralPath $p)) { return [int64]0 }
            $s = (Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
            if ($s) { [int64]$s } else { [int64]0 }
        }
        $rpDays = -1
        try {
            $rp = Get-ComputerRestorePoint -ErrorAction Stop | Sort-Object SequenceNumber | Select-Object -Last 1
            if ($rp) { $rpDays = [int]((Get-Date) - [Management.ManagementDateTimeConverter]::ToDateTime($rp.CreationTime)).TotalDays }
        } catch {}
        [pscustomobject]@{
            Temp        = (Size $env:TEMP) + (Size "$env:SystemRoot\Temp") + (Size "$env:LOCALAPPDATA\CrashDumps") +
                          (Size "$env:ProgramData\Microsoft\Windows\WER\ReportArchive") + (Size "$env:ProgramData\Microsoft\Windows\WER\ReportQueue") +
                          (Size "$env:SystemRoot\SoftwareDistribution\DeliveryOptimization\Cache")
            Update      = Size "$env:SystemRoot\SoftwareDistribution\Download"
            RestoreDays = $rpDays
            SysCrashes  = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = (Get-Date).AddDays(-30) } -ErrorAction SilentlyContinue).Count +
                          @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41; StartTime = (Get-Date).AddDays(-30) } -ErrorAction SilentlyContinue).Count
            DiskBad     = @(Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object { "$($_.HealthStatus)" -ne 'Healthy' }).Count
        }
    }
    $r = Wait-JobResponsive $job | Select-Object -Last 1

    $temp = [int64]0; $upd = [int64]0; $rpd = -1
    $crashes = 0; $diskBad = 0
    if ($r) { $temp = [int64]$r.Temp; $upd = [int64]$r.Update; $rpd = [int]$r.RestoreDays; $crashes = [int]$r.SysCrashes; $diskBad = [int]$r.DiskBad }

    $rb = [int64]0; $rbc = 0
    try {
        $items = (New-Object -ComObject Shell.Application).Namespace(10).Items()
        $rbc = $items.Count
        foreach ($i in $items) { $rb += [int64]$i.Size }
    } catch {}

    $sc   = @(Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue).Count
    $os   = Get-CimInstance Win32_OperatingSystem
    $mem  = [int][math]::Round((1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize) * 100)
    $d    = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    $dpct = $d.FreeSpace / $d.Size
    $up   = ((Get-Date) - $os.LastBootUpTime).Days

    $issues = New-Object System.Collections.ArrayList
    $junk = $temp + $upd + $rb
    $jp = [int][math]::Min(300, ($junk / 1MB) / 4)
    if ($jp -ge 10)        { [void]$issues.Add(@{ Pts = $jp; Text = "Clean $(Format-Size $junk) of junk files" }) }
    if ($dpct -lt 0.10)    { [void]$issues.Add(@{ Pts = 200; Text = "System drive is almost full" }) }
    elseif ($dpct -lt 0.20){ [void]$issues.Add(@{ Pts = 80;  Text = "System drive is getting full" }) }
    if ($up -ge 7)         { [void]$issues.Add(@{ Pts = 100; Text = "Restart - no reboot in $up days" }) }
    elseif ($up -ge 3)     { [void]$issues.Add(@{ Pts = 40;  Text = "Restart soon - up $up days" }) }
    if ($mem -ge 85)       { [void]$issues.Add(@{ Pts = 80;  Text = "Memory usage is high ($mem%)" }) }
    if ($sc -gt 8)         { [void]$issues.Add(@{ Pts = [int][math]::Min(120, ($sc - 8) * 12); Text = "Review $sc startup apps" }) }
    if ($rpd -lt 0 -or $rpd -gt 14) { [void]$issues.Add(@{ Pts = 80; Text = "Create a restore point" }) }
    if ($crashes -gt 0)    { [void]$issues.Add(@{ Pts = [int][math]::Min(180, $crashes * 60); Text = "Check Stability - $crashes crash(es) in 30 days" }) }
    if ($diskBad -gt 0)    { [void]$issues.Add(@{ Pts = 150; Text = "A drive reports a health problem" }) }

    $pen = 0; foreach ($i in $issues) { $pen += $i.Pts }
    $value = [int][math]::Max(0, 1000 - $pen)
    $tier  = if ($value -ge 850) { 2 } elseif ($value -ge 600) { 1 } else { 0 }
    $sorted = @($issues | Sort-Object { $_.Pts } -Descending)

    $script:Scan = @{
        Temp = $temp; Update = $upd; Recycle = $rb; RecycleCount = $rbc; Junk = $junk
        RestoreDays = $rpd; Startup = $sc; MemPct = $mem; DiskFree = $d.FreeSpace; DiskSize = $d.Size
        DiskPct = $dpct; UpDays = $up; Value = $value; Tier = $tier; Issues = $sorted; Crashes = $crashes
    }
    Update-Badges
    $newRank = Get-RankIndex $value
    if ($null -ne $script:State.Rank) {
        $oldRank = [int]$script:State.Rank
        if ($newRank -gt $oldRank) { Add-Activity 'DONE' "Ranked up: $($Ranks[$newRank].Name)!" "Score $value / 1000" }
        elseif ($newRank -lt $oldRank) {
            Add-Activity 'WARN' "Rank dropped to $($Ranks[$newRank].Name)" $(if ($sorted.Count) { 'Top fix: ' + $sorted[0].Text } else { "Score $value / 1000" })
        }
    }
    $script:State.Rank = $newRank
    Save-State
}

# ---------------------------------------------------------------- live data
function Sample-Live {
    try { $cpu = [float](Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'").PercentProcessorTime } catch { $cpu = [float]0 }
    try {
        $os  = Get-CimInstance Win32_OperatingSystem
        $mem = [float][math]::Round((1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize) * 100)
    } catch { $mem = [float]0 }
    $script:CpuNow = $cpu; $script:MemNow = $mem
    $script:CpuHist.Add($cpu); $script:RamHist.Add($mem)
    while ($script:CpuHist.Count -gt 40) { $script:CpuHist.RemoveAt(0) }
    while ($script:RamHist.Count -gt 40) { $script:RamHist.RemoveAt(0) }
}

function Update-Live {
    $L = $script:Live
    if ($L.CpuSpark) { $L.CpuSpark.Data = $script:CpuHist.ToArray(); $L.CpuSpark.Invalidate(); $L.CpuVal.Text = "● {0:N0}%" -f $script:CpuNow }
    if ($L.RamSpark) { $L.RamSpark.Data = $script:RamHist.ToArray(); $L.RamSpark.Invalidate(); $L.RamVal.Text = "● {0:N0}%" -f $script:MemNow }
    if ($L.Wave)     { $L.Wave.Data = $script:CpuHist.ToArray(); $L.Wave.Invalidate(); $L.WaveInfo.Text = "CPU {0:N0}%  ·  RAM {1:N0}%" -f $script:CpuNow, $script:MemNow }
    if ($L.MemInfo)  { $L.MemInfo.Text = "{0:N0}% in use" -f $script:MemNow }
}

# ---------------------------------------------------------------- UI factory
function New-Box {
    param($Parent, [int]$X, [int]$Y, [int]$W, [int]$H, $Fill = $null, $Border = $null, [int]$Radius = 10,
          [string]$Text = '', $Font = $null, $Fore = $null, [string]$Align = 'MiddleCenter')
    $b = New-Object SxBox
    $b.Location = New-Object Drawing.Point($X, $Y)
    $b.Size     = New-Object Drawing.Size($W, $H)
    if ($null -ne $Fill)   { $b.Fill = $Fill }
    if ($null -ne $Border) { $b.Border = $Border }
    $b.Radius = $Radius
    $b.Text   = $Text
    if ($null -ne $Font) { $b.Font = $Font }
    if ($null -ne $Fore) { $b.ForeColor = $Fore }
    $b.Align = [Drawing.ContentAlignment]$Align
    if ($null -ne $Parent) { $Parent.Controls.Add($b) }
    return $b
}

function New-Label {
    param($Parent, [string]$Text, [int]$X, [int]$Y, $Font, $Color, [int]$W = 0, [string]$TextAlign = '')
    $l = New-Object Windows.Forms.Label
    $l.Text        = $Text
    $l.Font        = $Font
    $l.ForeColor   = $Color
    $l.BackColor   = [Drawing.Color]::Transparent
    $l.UseMnemonic = $false
    $l.Location    = New-Object Drawing.Point($X, $Y)
    if ($W -gt 0) {
        $l.AutoSize     = $false
        $l.AutoEllipsis = $true
        $l.Size         = New-Object Drawing.Size($W, ($Font.Height + 4))
        if ($TextAlign) { $l.TextAlign = $TextAlign }
    } else { $l.AutoSize = $true }
    $Parent.Controls.Add($l)
    return $l
}

function New-Line($Parent, [int]$X, [int]$Y, [int]$W, [int]$H) {
    $l = New-Object Windows.Forms.Panel
    $l.Location  = New-Object Drawing.Point($X, $Y)
    $l.Size      = New-Object Drawing.Size($W, $H)
    $l.BackColor = $Clr.Line
    $Parent.Controls.Add($l)
    return $l
}

function New-Art {
    param($Parent, [string]$Kind, [int]$X, [int]$Y, [int]$W, [int]$H, [string]$Glyph = '')
    $a = New-Object SxArt
    $a.Kind     = $Kind
    $a.Location = New-Object Drawing.Point($X, $Y)
    $a.Size     = New-Object Drawing.Size($W, $H)
    $a.Accent   = $Clr.Orange
    if ($Glyph) { $a.Glyph = $Glyph; $a.GlyphFont = $Fnt.IconHuge }
    $Parent.Controls.Add($a)
    return $a
}

function New-Button {
    param($Parent, [int]$X, [int]$Y, [int]$W, [int]$H, [string]$Text, [string]$Style = 'dark',
          [string]$Name = '', [scriptblock]$Action = $null, [bool]$Rescan = $false, [string]$Nav = '',
          [scriptblock]$Direct = $null, $Font = $null, [bool]$NoGate = $false)
    if (-not $Font) { $Font = $Fnt.Btn }
    switch ($Style) {
        'primary' {
            $b = New-Box $Parent $X $Y $W $H $Clr.Orange $Clr.Orange 9 $Text $Font $Clr.OnOrange
            $b.GradientTo = $Clr.Orange2; $b.HoverFill = $Clr.OrangeHi; $b.HoverBorder = $Clr.OrangeHi
        }
        'segOn' {
            $b = New-Box $Parent $X $Y $W $H $Clr.OrangeSoft $Clr.OrangeLine 7 $Text $Font $Clr.Orange
        }
        'seg' {
            $b = New-Box $Parent $X $Y $W $H $null $null 7 $Text $Font $Clr.Muted
            $b.HoverFill = $Clr.BtnHover
        }
        default {
            $b = New-Box $Parent $X $Y $W $H $Clr.BtnFill $Clr.BtnFill 9 $Text $Font $Clr.Text
            $b.HoverFill = $Clr.BtnHover; $b.HoverBorder = $Clr.OrangeLine
        }
    }
    $b.Hoverable = $true
    $b.Cursor    = [Windows.Forms.Cursors]::Hand
    $b.Tag       = @{ Name = $Name; Action = $Action; Rescan = $Rescan; Nav = $Nav; Direct = $Direct; NoGate = $NoGate }
    $b.Add_Click({
        param($s, $e)
        $t = $s.Tag
        if (-not $t.Nav -and -not $t.NoGate -and -not $script:Licensed) { Show-Activate; return }
        if ($t.Nav) { Show-Page $t.Nav }
        elseif ($t.Direct) { & $t.Direct }
        elseif ($t.Action) { Invoke-Action $t.Name $t.Action $t.Rescan }
    })
    [void]$script:ActionButtons.Add($b)
    return $b
}

function Set-Badge($b, [string]$text, [string]$kind, [int]$right) {
    $k = $Kinds[$kind]
    $b.Text      = $text
    $b.Fill      = $k.Fill
    $b.Border    = $k.Border
    $b.ForeColor = $k.Fore
    $w = [Windows.Forms.TextRenderer]::MeasureText($text, $Fnt.Badge).Width + 14
    $b.Size = New-Object Drawing.Size($w, 22)
    $b.Left = $right - $w
    $b.Invalidate()
}

function New-Tile {
    param($Parent, [int]$X, [int]$Y, [int]$W, [int]$H, [string]$Title, [bool]$Hot = $false)
    $t = New-Box $Parent $X $Y $W $H $Clr.CardTop $Clr.CardBorder 14
    $t.GradientTo = $Clr.CardBottom
    if ($Hot) { $t.Fill = $Clr.HotTop; $t.Border = $Clr.OrangeLine }
    [void](New-Label $t $Title 16 14 $Fnt.Tile $Clr.Text)
    return $t
}

function Add-TileBadge($tile, [string]$text, [string]$kind = 'info') {
    $b = New-Box $tile 0 14 10 22 $null $null 6 '' $Fnt.Badge
    Set-Badge $b $text $kind ($tile.Width - 16)
    return $b
}

function New-Segmented {
    param($Parent, [int]$X, [int]$Y, [int]$W, [int]$H, [string[]]$Options, [int]$Selected, [scriptblock[]]$Actions, [string[]]$Names, [bool]$Direct = $false)
    $bg = New-Box $Parent $X $Y $W $H $Clr.Deep $Clr.DeepBorder 10
    $n  = $Options.Count
    $sw = [int][math]::Floor(($W - 8) / $n)
    for ($i = 0; $i -lt $n; $i++) {
        $nm = if ($Names) { $Names[$i] } else { '' }
        if ($i -eq $Selected) {
            [void](New-Button -Parent $bg -X (4 + $i * $sw) -Y 4 -W $sw -H ($H - 8) -Text $Options[$i] -Style 'segOn' -Direct { } -NoGate $Direct)
        } elseif ($Direct) {
            [void](New-Button -Parent $bg -X (4 + $i * $sw) -Y 4 -W $sw -H ($H - 8) -Text $Options[$i] -Style 'seg' -Direct $Actions[$i] -NoGate $true)
        } else {
            [void](New-Button -Parent $bg -X (4 + $i * $sw) -Y 4 -W $sw -H ($H - 8) -Text $Options[$i] -Style 'seg' -Name $nm -Action $Actions[$i])
        }
    }
    return $bg
}

function Refresh-Page { $null = $form.BeginInvoke([Windows.Forms.MethodInvoker]{ Show-Page $script:CurrentPage }) }

# ---------------------------------------------------------------- activity + status
function Render-Activity {
    $panel = $script:ActPanel
    if (-not $panel -or $panel.IsDisposed) { return }
    $old = @($panel.Controls)
    $panel.Controls.Clear()
    foreach ($ctl in $old) { $ctl.Dispose() }
    $w = $panel.Width
    $count = [math]::Min($script:Activity.Count, $script:ActMax)
    if ($count -eq 0) {
        [void](New-Label $panel 'Nothing yet - actions you run will show up here.' 4 6 $Fnt.Sub $Clr.Muted)
        return
    }
    for ($i = 0; $i -lt $count; $i++) {
        $a   = $script:Activity[$i]
        $k   = $Kinds[$TagKind[$a.Kind]]
        $row = New-Box $panel 0 ($i * 60) $w 52 $Clr.RowFill $Clr.RowBorder 10
        [void](New-Box $row 14 15 62 22 $k.Fill $k.Border 5 $a.Kind $Fnt.Badge $k.Fore)
        [void](New-Label $row $a.Title 90 8 $Fnt.Row $Clr.Text ($w - 330))
        [void](New-Label $row $a.Detail 91 29 $Fnt.Mono $Clr.Muted ($w - 330))
        if ($a.Pill) {
            $pw = [Windows.Forms.TextRenderer]::MeasureText($a.Pill, $Fnt.Badge).Width + 16
            [void](New-Box $row ($w - 86 - $pw) 15 $pw 22 $Clr.BtnFill $Clr.BtnBorder 5 $a.Pill $Fnt.Badge $Clr.Text)
        }
        [void](New-Label $row $a.Time ($w - 74) 17 $Fnt.Mono $Clr.Muted 60 'MiddleRight')
    }
}

function Update-Badges {
    $actBadge.Visible = $script:Unseen -gt 0
    $actBadge.Text    = "$($script:Unseen)"
}

function Add-Activity([string]$Kind, [string]$Title, [string]$Detail, [string]$Pill = '') {
    $script:Activity.Insert(0, @{ Kind = $Kind; Title = $Title; Detail = $Detail; Pill = $Pill; Time = (Get-Date -Format "HH:mm") })
    while ($script:Activity.Count -gt 20) { $script:Activity.RemoveAt(20) }
    if ($script:CurrentPage -ne 'Activity') { $script:Unseen++ }
    Write-FileLog ("[{0}] {1} - {2} {3}" -f $Kind, $Title, $Detail, $Pill)
    Update-Badges
    Render-Activity
    if (-not $script:ActPanel -or $script:ActPanel.IsDisposed) { Show-Toast $Kind $Title $Detail }
    Pump
}

function Set-HeaderStatus([string]$text, $color, [string]$glyph) {
    $hdrStatus.Text      = $text
    $hdrStatus.ForeColor = $color
    $hdrClock.Text       = $glyph
    $hdrClock.ForeColor  = $color
    $hdrClock.Left       = $hdrTitle.Right + 14
    $hdrStatus.Left      = $hdrClock.Right + 2
}

function Set-Status([string]$text) {
    Set-HeaderStatus $text $Clr.Orange (G 0xE895)
    Pump
}

function Set-Idle {
    if (-not $script:Licensed) { Set-HeaderStatus 'Locked · activate a license to use SYNTAX' $Clr.Orange (G 0xE72E); return }
    Set-HeaderStatus ("Last boost · " + (Format-Ago $script:State.LastBoost)) $Clr.Muted (G 0xE823)
}

function Set-Busy([bool]$busy, [string]$label = '') {
    $script:Busy = $busy
    foreach ($b in $script:ActionButtons) { if (-not $b.IsDisposed) { $b.Enabled = -not $busy } }
    foreach ($n in $script:NavItems) { $n.Enabled = -not $busy }
    if ($busy) {
        Set-HeaderStatus "Working · $label..." $Clr.Orange (G 0xE895)
        $form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    } else {
        Set-Idle
        $form.Cursor = [Windows.Forms.Cursors]::Default
    }
    Pump
}

function Invoke-Action([string]$name, [scriptblock]$action, [bool]$rescan = $false) {
    if ($script:Busy) { return }
    if (-not $script:Licensed) { Show-Activate; return }
    Set-Busy $true $name
    try   { & $action }
    catch { Add-Activity 'WARN' "$name failed" $_.Exception.Message }
    if ($rescan) { try { Invoke-Scan } catch {} }
    Set-Busy $false
    $null = $form.BeginInvoke([Windows.Forms.MethodInvoker]{ Show-Page $script:CurrentPage })
}

# ---------------------------------------------------------------- actions
$ActRestorePoint = {
    Set-Status "Creating restore point (can take a minute)..."
    $job = Start-Job -ScriptBlock {
        try { Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue } catch {}
        try {
            Checkpoint-Computer -Description "SYNTAX pre-optimization" -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningVariable w -WarningAction SilentlyContinue
            if ($w) { "WARN|$w" } else { "OK|" }
        } catch { "ERR|$($_.Exception.Message)" }
    }
    $res = [string](Wait-JobResponsive $job | Select-Object -Last 1)
    $parts = $res -split '\|', 2
    if ($parts[0] -eq 'OK') {
        Add-Activity 'DONE' 'Restore point created' 'You can roll back from System Restore if anything misbehaves'
        Set-LastRun 'Restore' 'created'
    } else {
        Add-Activity 'WARN' 'Restore point skipped' ("{0} (Windows allows one every 24h)" -f $parts[1])
        Set-LastRun 'Restore' 'skipped'
    }
}

$ActTemp = {
    $targets = @(
        @{ Name = "User temp";      Path = $env:TEMP },
        @{ Name = "Windows temp";   Path = "$env:SystemRoot\Temp" },
        @{ Name = "Crash dumps";    Path = "$env:LOCALAPPDATA\CrashDumps" },
        @{ Name = "Error reports";  Path = "$env:ProgramData\Microsoft\Windows\WER\ReportArchive" },
        @{ Name = "Report queue";   Path = "$env:ProgramData\Microsoft\Windows\WER\ReportQueue" },
        @{ Name = "Delivery cache"; Path = "$env:SystemRoot\SoftwareDistribution\DeliveryOptimization\Cache" }
    )
    $sum = [int64]0; $parts = @()
    foreach ($t in $targets) {
        Set-Status "Cleaning $($t.Name.ToLower())..."
        $freed = Clear-FolderContents $t.Path
        $sum += $freed
        if ($freed -gt 0) { $parts += "$($t.Name) $(Format-Size $freed)" }
    }
    $script:TotalFreed += $sum
    $detail = if ($parts.Count) { $parts -join ' · ' } else { 'Already clean - files in use were skipped' }
    Add-Activity 'DONE' 'Temp files cleaned' $detail (Format-Size $sum)
    Set-LastRun 'Temp' (Format-Size $sum)
    Mark-Cleanup
}

$ActRecycle = {
    $size = [int64]0; $count = 0
    try {
        $items = (New-Object -ComObject Shell.Application).Namespace(10).Items()
        $count = $items.Count
        foreach ($i in $items) { $size += [int64]$i.Size }
    } catch {}
    if ($count -eq 0) { Add-Activity 'INFO' 'Recycle Bin already empty' 'Nothing to remove'; Set-LastRun 'Recycle' 'empty'; return }
    if (-not $script:InQuick) {
        $r = [Windows.Forms.MessageBox]::Show("Permanently delete $count item(s) ($(Format-Size $size)) from the Recycle Bin?", "SYNTAX", "YesNo", "Warning")
        if ($r -ne 'Yes') { Add-Activity 'INFO' 'Recycle Bin left as-is' 'Cancelled by you'; return }
    }
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
    $script:TotalFreed += $size
    Add-Activity 'DONE' 'Recycle Bin emptied' "$count item(s) permanently removed" (Format-Size $size)
    Set-LastRun 'Recycle' (Format-Size $size)
    Mark-Cleanup
}

$ActUpdateCache = {
    Set-Status "Pausing Windows Update services..."
    Stop-Service -Name wuauserv, bits -Force -ErrorAction SilentlyContinue
    Set-Status "Clearing update downloads..."
    $freed = Clear-FolderContents "$env:SystemRoot\SoftwareDistribution\Download"
    Start-Service -Name wuauserv, bits -ErrorAction SilentlyContinue
    $script:TotalFreed += $freed
    Add-Activity 'DONE' 'Windows Update cache cleared' 'Old downloads removed · services restarted' (Format-Size $freed)
    Set-LastRun 'Update' (Format-Size $freed)
    Mark-Cleanup
}

$ActDns = {
    Clear-DnsClientCache
    Add-Activity 'DONE' 'DNS cache flushed' 'Stale website lookups cleared'
    Set-LastRun 'Dns' 'flushed'
}

$ActDrives = {
    Set-Status "Optimizing drives (hard drives can take a while)..."
    $job = Start-Job -ScriptBlock {
        Get-Volume | Where-Object { $_.DriveType -eq 'Fixed' -and $_.DriveLetter } | ForEach-Object {
            $l = $_.DriveLetter
            try   { Optimize-Volume -DriveLetter $l -ErrorAction Stop; "OK|${l}: optimized" }
            catch { "ERR|${l}: $($_.Exception.Message)" }
        }
    }
    $lines = @(Wait-JobResponsive $job)
    $ok    = @($lines | Where-Object { $_ -like 'OK|*' }).Count
    $text  = ($lines | ForEach-Object { ($_ -split '\|', 2)[1] }) -join ' · '
    $kind  = if ($ok -eq $lines.Count -and $ok -gt 0) { 'DONE' } else { 'WARN' }
    Add-Activity $kind 'Drives optimized' $text $script:SysMedia
    Set-LastRun 'Drives' "$ok drive(s)"
}

$ActPowerHigh = {
    if (((powercfg /list) -join " ") -match '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c') {
        powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c | Out-Null
        Add-Activity 'DONE' 'Power plan: High Performance' 'Uses more power · switch back to Balanced any time'
    } else {
        Add-Activity 'WARN' 'High Performance not available' 'Use Settings > System > Power > Power mode > Best performance'
    }
}

$ActPowerBalanced = {
    powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e | Out-Null
    Add-Activity 'DONE' 'Power plan: Balanced' 'Back to the Windows default'
}

$ActStartup = {
    $items = @(Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue)
    $names = ($items | Select-Object -ExpandProperty Name -First 6) -join ' · '
    if (-not $names) { $names = 'None found' }
    Add-Activity 'INFO' "$($items.Count) startup apps found" $names
    Start-Process taskmgr.exe -ArgumentList "/0 /startup"
    Set-LastRun 'Startup' "$($items.Count) apps"
}

$ActProcesses = {
    $top = Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 10
    $detail = ($top | Select-Object -First 5 | ForEach-Object { "$($_.ProcessName) $(Format-Size $_.WorkingSet64)" }) -join ' · '
    $total  = ($top | Measure-Object WorkingSet64 -Sum).Sum
    Add-Activity 'INFO' 'Top memory users' $detail ("Top 10: " + (Format-Size $total))
    Set-LastRun 'Mem' 'checked'
}

$ActRepair = {
    $cmd = "Write-Host 'SYNTAX - System file repair' -ForegroundColor DarkYellow; " +
           "DISM /Online /Cleanup-Image /RestoreHealth; sfc /scannow; " +
           "Write-Host ''; Write-Host 'Done. You can close this window.' -ForegroundColor Green"
    Start-Process powershell.exe -ArgumentList "-NoProfile -NoExit -Command $cmd"
    Add-Activity 'INFO' 'System repair started' 'DISM + SFC running in a separate window (15-30 min)'
    Set-LastRun 'Repair' 'started'
}

$ActBoost0 = { if (Set-BoostMode 0) { Add-Activity 'DONE' 'CPU boost: Off' 'Cooler and quieter · lower peak speed' } else { Add-Activity 'WARN' 'CPU boost not changed' 'This setting is not available on this PC' } }
$ActBoost1 = { if (Set-BoostMode 1) { Add-Activity 'DONE' 'CPU boost: Normal' 'Standard Windows turbo behaviour' } else { Add-Activity 'WARN' 'CPU boost not changed' 'This setting is not available on this PC' } }
$ActBoost2 = { if (Set-BoostMode 2) { Add-Activity 'DONE' 'CPU boost: Max' 'Aggressive turbo when plugged in · a bit more heat' } else { Add-Activity 'WARN' 'CPU boost not changed' 'This setting is not available on this PC' } }

$ActHagsOn = {
    if ($script:Pc.Build -lt 19041) { Add-Activity 'WARN' 'GPU scheduling not available' 'Needs Windows 10 2004 or newer'; return }
    Set-Hags 2
    Add-Activity 'DONE' 'GPU hardware scheduling: On' 'Restart your PC to apply'
}
$ActHagsOff = { Set-Hags 1; Add-Activity 'DONE' 'GPU hardware scheduling: Off' 'Restart your PC to apply' }

$OpenOcTools = {
    $tools = $script:OcTools
    if (-not $tools -or $tools.Count -eq 0) {
        [void][Windows.Forms.MessageBox]::Show(
            "No overclocking tools were found on this PC.`n`n" +
            "Real CPU / GPU overclocking needs your hardware maker's tool:`n`n" +
            "  - NVIDIA GPU: NVIDIA App or MSI Afterburner`n" +
            "  - AMD GPU: AMD Software: Adrenalin Edition (Performance > Tuning)`n" +
            "  - AMD Ryzen CPU: AMD Ryzen Master`n" +
            "  - Intel K-series CPU: Intel Extreme Tuning Utility (XTU)`n`n" +
            "Overclocking can cause crashes and may void your warranty. Change one thing at a time and test.",
            "SYNTAX - Overclocking tools", "OK", "Information")
        return
    }
    $menu = New-Object Windows.Forms.ContextMenuStrip
    foreach ($k in ($tools.Keys | Sort-Object)) {
        $it = $menu.Items.Add($k)
        $it.Tag = $tools[$k]
        $it.Add_Click({ param($s, $e) Start-Process -FilePath $s.Tag; Add-Activity 'INFO' "Opened $($s.Text)" 'Change one thing at a time and test stability' })
    }
    $menu.Show([Windows.Forms.Cursor]::Position)
}

$ActAutoTune = {
    $plan = @(Get-TunePlan | Where-Object { $_.Apply })
    if (-not $script:State.Tune) {
        $script:State.Tune = @{ PowerGuid = (Get-PowerPlan).Guid; GameMode = (Get-GameMode); Hags = (Get-Hags); BoostPlan = $null; Boost = $null; Applied = $null }
        Save-State
    }
    $restart = $false; $n = 0
    foreach ($st in $plan) {
        Set-Status "Auto Tune · $($st.Title)..."
        switch ($st.Id) {
            'restore' { & $ActRestorePoint }
            'junk'    { & $ActTemp; & $ActUpdateCache }
            'power'   { & $ActPowerHigh }
            'boost'   {
                if (-not $script:State.Tune.BoostPlan) {
                    $script:State.Tune.BoostPlan = (Get-PowerPlan).Guid
                    $script:State.Tune.Boost = Get-BoostMode
                    Save-State
                }
                if (Set-BoostMode 2) { Add-Activity 'DONE' 'CPU boost: Max' 'Aggressive turbo when plugged in' }
            }
            'game'    { Set-GameMode 1; Add-Activity 'DONE' 'Game Mode on' 'Windows prioritises the game in focus' }
            'hags'    { Set-Hags 2; $restart = $true; Add-Activity 'DONE' 'GPU hardware scheduling on' 'Takes effect after a restart' }
            'trim'    {
                $letter = $env:SystemDrive.Substring(0, 1)
                $job = Start-Job -ScriptBlock { param($l) try { Optimize-Volume -DriveLetter $l -ReTrim -ErrorAction Stop; 'OK' } catch { "ERR|$($_.Exception.Message)" } } -ArgumentList $letter
                $r = [string](Wait-JobResponsive $job | Select-Object -Last 1)
                if ($r -eq 'OK') { Add-Activity 'DONE' 'SSD trimmed' "$env:SystemDrive drive · keeps writes fast" }
                else { Add-Activity 'WARN' 'SSD trim skipped' ($r -replace '^ERR\|', '') }
            }
            'dns'     { & $ActDns }
        }
        $n++
    }
    $script:State.Tune.Applied = (Get-Date).ToString('o')
    Save-State
    $detail = "$n steps applied" + $(if ($restart) { ' · restart to finish' } else { '' })
    Add-Activity 'DONE' 'Auto Tune complete' $detail
    if ($restart) {
        [void][Windows.Forms.MessageBox]::Show("Auto Tune is done.`n`nRestart your PC to finish turning on GPU hardware scheduling.", "SYNTAX - Auto Tune", "OK", "Information")
    }
}

$ActRevertTune = {
    $t = $script:State.Tune
    if (-not $t) { Add-Activity 'INFO' 'Nothing to revert' 'Auto Tune has not changed anything yet'; return }
    if ($t.BoostPlan -and $null -ne $t.Boost -and [int]$t.Boost -ge 0) {
        powercfg /setacvalueindex $t.BoostPlan sub_processor PERFBOOSTMODE ([int]$t.Boost) | Out-Null
    }
    if ($t.PowerGuid) { powercfg /setactive $t.PowerGuid | Out-Null }
    if ($null -ne $t.GameMode) { Set-GameMode ([int]$t.GameMode) }
    $hagsChanged = $false
    if ($null -ne $t.Hags) { $hagsChanged = ((Get-Hags) -ne [int]$t.Hags); Set-Hags ([int]$t.Hags) }
    $script:State.Tune = $null
    Save-State
    $extra = if ($hagsChanged) { ' · restart to finish' } else { '' }
    Add-Activity 'DONE' 'Auto Tune reverted' ("Power plan, CPU boost, Game Mode and GPU scheduling restored" + $extra)
}

# ---------------------------------------------------------------- toggles (Customize / Game Hub)
$ThemeKey   = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$AdvKey     = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$ClassicKey = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'
$DvrKey1    = 'HKCU:\System\GameConfigStore'
$DvrKey2    = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'
$MouseKey   = 'HKCU:\Control Panel\Mouse'
$ToggleNames = @{ dark = 'Dark mode'; transp = 'Transparency'; taskleft = 'Taskbar on the left'; ext = 'File extensions'; hidden = 'Hidden files'
                  classic = 'Classic right-click menu'; gamemode = 'Game Mode'; dvr = 'Background recording'; mouseacc = 'Mouse acceleration' }

function Get-RegValue($path, $name, $default) {
    try { return (Get-ItemProperty -Path $path -Name $name -ErrorAction Stop).$name } catch { return $default }
}

function Set-RegDword($path, $name, [int]$val) {
    if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
    New-ItemProperty -Path $path -Name $name -Value $val -PropertyType DWord -Force | Out-Null
}

function Get-Toggle([string]$id) {
    switch ($id) {
        'dark'     { return ([int](Get-RegValue $ThemeKey 'AppsUseLightTheme' 1) -eq 0) }
        'transp'   { return ([int](Get-RegValue $ThemeKey 'EnableTransparency' 1) -eq 1) }
        'taskleft' { return ([int](Get-RegValue $AdvKey 'TaskbarAl' 1) -eq 0) }
        'ext'      { return ([int](Get-RegValue $AdvKey 'HideFileExt' 1) -eq 0) }
        'hidden'   { return ([int](Get-RegValue $AdvKey 'Hidden' 2) -eq 1) }
        'classic'  { return (Test-Path "$ClassicKey\InprocServer32") }
        'gamemode' { return ((Get-GameMode) -ne 0) }
        'dvr'      { return ([int](Get-RegValue $DvrKey1 'GameDVR_Enabled' 1) -eq 1) }
        'mouseacc' { return ([string](Get-RegValue $MouseKey 'MouseSpeed' '1') -ne '0') }
    }
    return $false
}

function Set-Toggle([string]$id, [bool]$on) {
    $v = [int]$on
    switch ($id) {
        'dark'     { Set-RegDword $ThemeKey 'AppsUseLightTheme' (1 - $v); Set-RegDword $ThemeKey 'SystemUsesLightTheme' (1 - $v); [SxNative]::Broadcast('ImmersiveColorSet') }
        'transp'   { Set-RegDword $ThemeKey 'EnableTransparency' $v; [SxNative]::Broadcast('ImmersiveColorSet') }
        'taskleft' { Set-RegDword $AdvKey 'TaskbarAl' (1 - $v); [SxNative]::Broadcast('TraySettings') }
        'ext'      { Set-RegDword $AdvKey 'HideFileExt' (1 - $v); [SxNative]::RefreshShell() }
        'hidden'   { Set-RegDword $AdvKey 'Hidden' $(if ($on) { 1 } else { 2 }); [SxNative]::RefreshShell() }
        'classic'  {
            if ($on) {
                New-Item -Path "$ClassicKey\InprocServer32" -Force | Out-Null
                Set-ItemProperty -Path "$ClassicKey\InprocServer32" -Name '(default)' -Value ''
            } else { Remove-Item -Path $ClassicKey -Recurse -Force -ErrorAction SilentlyContinue }
            Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
        }
        'gamemode' { Set-GameMode $v }
        'dvr'      { Set-RegDword $DvrKey1 'GameDVR_Enabled' $v; Set-RegDword $DvrKey2 'AppCaptureEnabled' $v }
        'mouseacc' { [void][SxNative]::SetMouseAccel($on) }
    }
    $onOff = if ($on) { 'On' } else { 'Off' }
    $extra = 'Applied'
    if ($id -eq 'classic')  { $extra = 'Explorer restarted to apply' }
    if ($id -eq 'dvr')      { $extra = $(if ($on) { 'Xbox Game Bar can record in the background' } else { 'Frees up GPU and CPU while gaming' }) }
    if ($id -eq 'mouseacc') { $extra = $(if ($on) { 'Windows pointer precision on' } else { '1:1 mouse movement for consistent aim' }) }
    Add-Activity 'DONE' "$($ToggleNames[$id]): $onOff" $extra
}

function New-ToggleDef([string]$id, [string]$title, [int]$glyph, [string]$info, [bool]$avail = $true) {
    $on = Get-Toggle $id
    $d = @{ Title = $title; Glyph = (G $glyph); Info = $info; Sub = ("Currently: " + $(if ($on) { 'On' } else { 'Off' }))
            Badge = $(if ($on) { 'ON' } else { 'OFF' }); Kind = $(if ($on) { 'ok' } else { 'info' }) }
    if ($avail) {
        $d.Seg = @{ Options = @('Off', 'On'); Selected = $(if ($on) { 1 } else { 0 })
                    Actions = @([scriptblock]::Create("Set-Toggle '$id' `$false"), [scriptblock]::Create("Set-Toggle '$id' `$true"))
                    Names = @("Turning off $title", "Turning on $title") }
    } else {
        $d.Badge = 'WIN 11'; $d.Kind = 'info'; $d.Sub = 'Windows 11 only'; $d.Btn = 'Not available'; $d.Direct = { }; $d.NoGate = $true
    }
    return $d
}

# ---------------------------------------------------------------- stability + disks
function Get-StabilityInfo {
    $r = @{ Index = $null; Bsod = 0; Unexpected = 0; AppCrashes = 0; TopApps = ''; DiskHealth = 'Unknown'; DiskDetail = ''; PendingRestart = $false }
    try {
        $m = Get-CimInstance Win32_ReliabilityStabilityMetrics -ErrorAction Stop | Sort-Object TimeGenerated -Descending | Select-Object -First 1
        if ($m) { $r.Index = [math]::Round([double]$m.SystemStabilityIndex, 1) }
    } catch {}
    $since30 = (Get-Date).AddDays(-30); $since7 = (Get-Date).AddDays(-7)
    $bsodEv = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $since30 } -ErrorAction SilentlyContinue)
    $pwrEv  = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41; StartTime = $since30 } -ErrorAction SilentlyContinue)
    $r.Bsod = $bsodEv.Count
    $r.Unexpected = $pwrEv.Count
    $sys = @()
    foreach ($e in $bsodEv) { $sys += New-Object psobject -Property @{ Type = 'BSOD'; When = $e.TimeCreated } }
    foreach ($e in $pwrEv)  { $sys += New-Object psobject -Property @{ Type = 'POWER'; When = $e.TimeCreated } }
    $r.SysList = @($sys | Sort-Object When -Descending | Select-Object -First 3)
    $apps = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Application Error'; Id = 1000; StartTime = $since7 } -ErrorAction SilentlyContinue)
    $r.AppCrashes = $apps.Count
    $r.AppList = @($apps | Group-Object { [string]$_.Properties[0].Value } | Sort-Object Count -Descending | Select-Object -First 6 | ForEach-Object {
        New-Object psobject -Property @{ Name = $_.Name; Count = $_.Count; Last = ($_.Group | Sort-Object TimeCreated -Descending | Select-Object -First 1).TimeCreated }
    })
    $r.TopApps = ($apps | ForEach-Object { [string]$_.Properties[0].Value } | Group-Object | Sort-Object Count -Descending |
                  Select-Object -First 4 | ForEach-Object { "$($_.Name) x$($_.Count)" }) -join ' · '
    $disks = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
    if ($disks.Count) {
        $r.DiskHealth = if (@($disks | Where-Object { "$($_.HealthStatus)" -ne 'Healthy' }).Count) { 'Needs attention' } else { 'Healthy' }
        $r.DiskDetail = ($disks | ForEach-Object {
            $rc = $null
            try { $rc = $_ | Get-StorageReliabilityCounter -ErrorAction Stop } catch {}
            $t = if ($rc -and $rc.Temperature) { " $($rc.Temperature)C" } else { '' }
            $w = if ($rc -and $null -ne $rc.Wear) { " $($rc.Wear)% worn" } else { '' }
            "$($_.MediaType)$t$w"
        }) -join ' · '
    }
    $r.PendingRestart = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
                        (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
    return $r
}

function Show-CrashDialog {
    $st = $script:Stab
    if (-not $st) { return }
    $rows = New-Object System.Collections.ArrayList
    foreach ($e in @($st.SysList)) {
        if (-not $e) { continue }
        $w = [datetime]$e.When
        $ttl = if ($e.Type -eq 'BSOD') { 'Blue screen (system crash)' } else { 'Unexpected shutdown or power loss' }
        [void]$rows.Add(@{ Tag = [string]$e.Type; Kind = 'bad'; Title = $ttl; Detail = $w.ToString('ddd d MMM yyyy, HH:mm'); Right = (Format-Ago $w) })
    }
    foreach ($a in @($st.AppList)) {
        if (-not $a) { continue }
        $last = if ($a.Last) { Format-Ago ([datetime]$a.Last) } else { '' }
        [void]$rows.Add(@{ Tag = 'APP'; Kind = 'warn'; Title = [string]$a.Name; Detail = "Crashed $($a.Count) time(s) in the last 7 days"; Right = $last })
    }
    $n = [math]::Min($rows.Count, 9)
    $h = 150 + [math]::Max(1, $n) * 58 + 76
    $dlg = New-Object SxForm
    $dlg.Text = 'SYNTAX - Crash report'
    $dlg.ClientSize = New-Object Drawing.Size(640, $h)
    $dlg.StartPosition = 'CenterParent'
    $dlg.ShowInTaskbar = $false
    $dlg.ForeColor = $Clr.Text
    $dlg.Font = $Fnt.Sub
    if ($script:AppIcon) { $dlg.Icon = $script:AppIcon }
    $script:CrashDlg = $dlg
    New-TitleBar $dlg 'Crashes' $false
    [void](New-Label $dlg 'Crash report' 22 50 $Fnt.H1 $Clr.Text)
    [void](New-Label $dlg ("{0} blue screens and {1} unexpected shutdowns in 30 days  ·  {2} app crashes in 7 days" -f $st.Bsod, $st.Unexpected, $st.AppCrashes) 24 86 $Fnt.Sub $Clr.Muted 592)
    [void](New-Label $dlg 'Unexpected shutdowns also count holding the power button, a hard reset or a power cut.' 24 108 $Fnt.Mono $Clr.Muted 592)
    $panel = New-Object Windows.Forms.Panel
    $panel.Location = New-Object Drawing.Point(24, 140)
    $panel.Size = New-Object Drawing.Size(592, ([math]::Max(1, $n) * 58))
    $panel.BackColor = [Drawing.Color]::Transparent
    $dlg.Controls.Add($panel)
    if ($n -eq 0) { [void](New-Label $panel 'No crashes found - nice!' 2 14 $Fnt.Row $Kinds.ok.Fore) }
    for ($i = 0; $i -lt $n; $i++) {
        $rw = $rows[$i]
        Add-InfoRow $panel ($i * 58) $rw.Tag $rw.Kind $rw.Title $rw.Detail $rw.Right
    }
    [void](New-Button -Parent $dlg -X 24 -Y ($h - 62) -W 220 -H 42 -Text 'Open Reliability Monitor' -NoGate $true -Direct { Start-Process perfmon.exe -ArgumentList '/rel' })
    [void](New-Button -Parent $dlg -X 496 -Y ($h - 62) -W 120 -H 42 -Text 'Close' -Style 'primary' -NoGate $true -Direct { $script:CrashDlg.Close() })
    [void]$dlg.ShowDialog($form)
    $dlg.Dispose()
}

function Show-Toast([string]$Kind, [string]$Title, [string]$Detail) {
    if (-not $form -or -not $form.IsHandleCreated) { return }
    if ($script:Toast -and -not $script:Toast.IsDisposed) { $script:Toast.Dispose() }
    $k = $Kinds[$TagKind[$Kind]]
    $tw = 420
    $t = New-Box $form ($WinW - 16 - $tw) ($WinH - 16 - 64) $tw 64 $Clr.Panel $k.Border 12
    [void](New-Box $t 14 21 62 22 $k.Fill $k.Border 5 $Kind $Fnt.Badge $k.Fore)
    [void](New-Label $t $Title 88 11 $Fnt.Row $Clr.Text ($tw - 104))
    [void](New-Label $t $Detail 89 33 $Fnt.Mono $Clr.Muted ($tw - 104))
    $t.Cursor = [Windows.Forms.Cursors]::Hand
    foreach ($ctl in @($t) + @($t.Controls)) {
        $ctl.Add_Click({ if ($script:Toast -and -not $script:Toast.IsDisposed) { $script:Toast.Dispose() }; $script:Toast = $null })
    }
    $t.BringToFront()
    $script:Toast = $t
    $toastTimer.Stop()
    $toastTimer.Start()
}

function Update-Stability {
    if ($script:Busy) { return }
    Set-Busy $true 'Checking stability'
    $job = Start-Job -ScriptBlock ([scriptblock]::Create(${function:Get-StabilityInfo}.ToString()))
    $r = Wait-JobResponsive $job | Select-Object -Last 1
    $script:Stab = if ($r) { $r } else { @{ Index = $null; Bsod = 0; Unexpected = 0; AppCrashes = 0; TopApps = ''; DiskHealth = 'Unknown'; DiskDetail = ''; PendingRestart = $false } }
    Set-Busy $false
    if ($script:CurrentPage -eq 'Stability') { Show-Page 'Stability' }
}

function Invoke-DriveOptimize([string]$l) {
    Set-Status "Optimizing drive ${l}: (hard drives can take a while)..."
    $job = Start-Job -ScriptBlock { param($x) try { Optimize-Volume -DriveLetter $x -ErrorAction Stop; 'OK' } catch { "ERR|$($_.Exception.Message)" } } -ArgumentList $l
    $r = [string](Wait-JobResponsive $job | Select-Object -Last 1)
    if ($r -eq 'OK') { Add-Activity 'DONE' "Drive ${l}: optimized" 'TRIM for SSDs · defrag for hard drives' }
    else { Add-Activity 'WARN' "Drive ${l}: not optimized" ($r -replace '^ERR\|', '') }
    Set-LastRun "Drive$l" 'optimized'
}

$ActChkdsk = {
    Start-Process cmd.exe -ArgumentList "/k title SYNTAX - Check disk & chkdsk $env:SystemDrive /scan"
    Add-Activity 'INFO' 'Disk check started' "chkdsk $env:SystemDrive /scan is running in its own window (safe while you use your PC)"
    Set-LastRun 'Chkdsk' 'started'
}

$ActRestart = {
    $r = [Windows.Forms.MessageBox]::Show("Restart your PC now?`n`nSave anything you're working on first. Windows restarts in 15 seconds.", "SYNTAX - Restart", "YesNo", "Question")
    if ($r -ne 'Yes') { Add-Activity 'INFO' 'Restart cancelled' 'Nothing was changed'; return }
    Add-Activity 'INFO' 'Restarting' 'Your PC will restart in 15 seconds'
    shutdown.exe /r /t 15 /c "SYNTAX: restarting in 15 seconds" | Out-Null
}

$ActMemTest = {
    Start-Process mdsched.exe
    Add-Activity 'INFO' 'Windows Memory Diagnostic opened' 'Choose "Restart now" to test your RAM'
    Set-LastRun 'MemTest' 'opened'
}

function Invoke-SelfTest {
    $tests = [ordered]@{
        'System info'      = { [bool](Get-CimInstance Win32_OperatingSystem -ErrorAction Stop) }
        'Power settings'   = { powercfg /getactivescheme | Out-Null; $LASTEXITCODE -eq 0 }
        'CPU boost'        = { (Get-BoostMode) -ge 0 }
        'Settings access'  = { $k = 'HKCU:\Software\SYNTAX'; Set-RegDword $k 'SelfTest' 1; $ok = ([int](Get-RegValue $k 'SelfTest' 0) -eq 1); Remove-Item $k -Recurse -Force -ErrorAction SilentlyContinue; $ok }
        'Event logs'       = { [bool](Get-WinEvent -LogName System -MaxEvents 1 -ErrorAction Stop) }
        'Drives'           = { @(Get-Volume -ErrorAction Stop | Where-Object { $_.DriveLetter }).Count -gt 0 }
        'Restore points'   = { Get-ComputerRestorePoint -ErrorAction Stop | Out-Null; $true }
        'Background tasks' = { $j = Start-Job -ScriptBlock { 21 * 2 }; ([int](Wait-JobResponsive $j | Select-Object -Last 1)) -eq 42 }
        'Graphics drawing' = { $b = New-Object Drawing.Bitmap(64, 64); $gr = [Drawing.Graphics]::FromImage($b); [SxArt]::DrawRank($gr, 32, 32, 20, 6, $true, 32); $gr.Dispose(); $b.Dispose(); $true }
        'License'          = { $script:Licensed }
    }
    if ($UpdateBaseUrl -match '^https://') {
        $tests['Update server'] = { $vv = $null; [version]::TryParse((Get-WebText ($UpdateBaseUrl.TrimEnd('/') + '/version.txt')), [ref]$vv) }
    }
    $fails = @(); $n = 0
    foreach ($name in $tests.Keys) {
        Set-Status "Self-test · $name..."
        $ok = $false
        try { $ok = [bool](& $tests[$name]) } catch { $ok = $false }
        if (-not $ok) { $fails += $name }
        $n++
    }
    Dump-Errors
    if ($fails.Count -eq 0) { Add-Activity 'DONE' "Self-test passed ($n/$n)" 'Every SYNTAX feature can run on this PC' }
    else { Add-Activity 'WARN' ("Self-test: {0}/{1} passed" -f ($n - $fails.Count), $n) ("Problems: " + ($fails -join ', ')) }
}

function Check-Updates {
    if ($UpdateBaseUrl -notmatch '^https://') { Add-Activity 'INFO' 'Auto-update not set up' 'This copy has no update address yet'; return }
    $script:UpdErr = $null
    Set-Busy $true 'Checking for updates'
    Invoke-AutoUpdate -Force $true
    Set-Busy $false
    if ($script:UpdErr) { Add-Activity 'WARN' 'Update check failed' $script:UpdErr }
    else { Add-Activity 'INFO' "You're up to date" "v$AppVersion is the latest version" }
}

$ActQuick = {
    $r = [Windows.Forms.MessageBox]::Show(
        "Boost will:`n`n  - create a restore point`n  - clean temp files`n  - empty the Recycle Bin`n  - clear the Windows Update cache`n  - flush the DNS cache`n`nContinue?",
        "SYNTAX - Boost", "YesNo", "Question")
    if ($r -ne 'Yes') { Add-Activity 'INFO' 'Boost cancelled' 'Nothing was changed'; return }
    $start = $script:TotalFreed
    $script:InQuick = $true
    try {
        & $ActRestorePoint
        & $ActTemp
        & $ActRecycle
        & $ActUpdateCache
        & $ActDns
    } finally { $script:InQuick = $false }
    $script:State.LastBoost = Get-Date
    Save-State
    Add-Activity 'DONE' 'Boost complete' 'Restore point · temp · Recycle Bin · update cache · DNS' (Format-Size ($script:TotalFreed - $start))
}

# ---------------------------------------------------------------- pages
$PageTitles = @{ Home = 'Home'; Optimize = 'Optimize'; AutoTune = 'Auto Tune'; Cleanup = 'Cleanup'; Tools = 'Tools'; Activity = 'Activity'
                Stability = 'Stability'; DiskTools = 'Disk Tools'; Customize = 'Customize'; GameHub = 'Game Hub'; Restore = 'Restore'; Help = 'Help'; Settings = 'Settings' }
$NavParent = @{ AutoTune = 'Optimize'; Cleanup = 'DiskTools'; Tools = 'Stability' }

function Add-ActivitySection($P, [int]$y, [int]$max) {
    [void](New-Box $P 2 ($y + 10) 8 8 $Clr.Orange $null 4)
    [void](New-Label $P 'Recent activity' 16 $y $Fnt.H2 $Clr.Text)
    $lnk = New-Label $P 'View full log  →' ($P.Width - 150) ($y + 3) $Fnt.Sub $Clr.Muted 150 'MiddleRight'
    $lnk.Cursor = [Windows.Forms.Cursors]::Hand
    $lnk.Add_MouseEnter({ param($s, $e) $s.ForeColor = $Clr.Orange })
    $lnk.Add_MouseLeave({ param($s, $e) $s.ForeColor = $Clr.Muted })
    $lnk.Add_Click({ Dump-Errors; if (Test-Path $LogFile) { Start-Process notepad.exe -ArgumentList "`"$LogFile`"" } })
    $panel = New-Object Windows.Forms.Panel
    $panel.Location  = New-Object Drawing.Point(0, ($y + 34))
    $panel.Size      = New-Object Drawing.Size($P.Width, ($max * 60))
    $panel.BackColor = [Drawing.Color]::Transparent
    $P.Controls.Add($panel)
    $script:ActPanel = $panel
    $script:ActMax   = $max
    Render-Activity
}

function Build-Home($P) {
    $s  = $script:Scan
    $ri = if ($s) { Get-RankIndex $s.Value } else { -1 }

    # rank hero
    $hero = New-Box $P 0 0 420 440 $Clr.Deep $Clr.CardBorder 14
    $hero.GradientTo = $Clr.Base
    $art = New-Art $hero 'hero' 1 1 418 438
    $art.RankTier = $ri
    [void](New-Label $art 'YOUR RANK' 22 18 $Fnt.MonoXs $Clr.Muted)
    if ($ri -ge 0) {
        $rk = $Ranks[$ri]
        [void](New-Label $art $rk.Name 19 32 $Fnt.Score $rk.Color)
        [void](New-Label $art "$($s.Value)" 258 18 $Fnt.Score $Clr.Text 140 'MiddleRight')
        [void](New-Label $art '/ 1000' 258 62 $Fnt.Mono $Clr.Muted 140 'MiddleRight')
        if ($ri -lt $Ranks.Count - 1) {
            $nx = $Ranks[$ri + 1]
            $pct = ($s.Value - $rk.Min) / [double]($nx.Min - $rk.Min)
            $ptxt = "$($nx.Min - $s.Value) pts to $($nx.Name)"
        } else { $pct = 1.0; $ptxt = 'Top rank reached' }
        [void](New-Label $art $ptxt 22 384 $Fnt.Row $Clr.Text 260)
        $tip = if ($s.Issues.Count) { 'Fix: ' + $s.Issues[0].Text } else { 'Nothing to fix' }
        [void](New-Label $art $tip 22 352 $Fnt.Mono $Clr.Muted 374)
        $barW = 374
        $fw = [int][math]::Max(8, $barW * [math]::Min(1, [math]::Max(0, $pct)))
        $fill = New-Box $art 22 410 $fw 8 $rk.Color $null 4
        [void](New-Box $art 22 410 $barW 8 $Clr.Track $null 4)
        $fill.BringToFront()
    } else {
        [void](New-Label $art 'Scanning...' 19 32 $Fnt.Score $Clr.Text)
    }

    # rank ladder
    $lad = New-Box $P 0 452 420 120 $Clr.CardTop $Clr.CardBorder 14
    $lad.GradientTo = $Clr.CardBottom
    $cellW = 58
    $x0l = [int]((420 - $cellW * $Ranks.Count) / 2)
    for ($i = 0; $i -lt $Ranks.Count; $i++) {
        $got = ($ri -ge 0 -and $i -le $ri)
        $cx0 = $x0l + $i * $cellW
        # the current rank sits inside its own highlighted frame (siblings can't overlap a transparent frame)
        if ($i -eq $ri) {
            $cell = New-Box $lad $cx0 3 $cellW 112 (With-Alpha $Ranks[$i].Color 22) $Ranks[$i].Color 10
            $ox = 0; $oy = -3
        } else { $cell = $lad; $ox = $cx0; $oy = 0 }
        $ra = New-Art $cell 'rank' $ox (8 + $oy) $cellW 64
        $ra.Value = $i
        $ra.Active = $got
        $col = if ($i -eq $ri) { $Ranks[$i].Color } elseif ($got) { $Clr.Text } else { $Clr.Muted }
        [void](New-Label $cell $Ranks[$i].Name.ToUpper() ($ox + 2) (76 + $oy) $Fnt.MonoXs $col ($cellW - 4) 'MiddleCenter')
        [void](New-Label $cell "$($Ranks[$i].Min)+" ($ox + 2) (93 + $oy) $Fnt.MonoXs $Clr.Muted ($cellW - 4) 'MiddleCenter')
    }

    $lc = New-Box $P 0 584 420 76 $Clr.CardTop $Clr.CardBorder 14
    $lc.GradientTo = $Clr.CardBottom
    [void](New-Box $lc 16 20 36 36 $Clr.IconFill $Clr.IconBorder 9 (G 0xE74D) $Fnt.Icon $Clr.Orange)
    [void](New-Label $lc 'Last cleanup' 64 27 $Fnt.Row $Clr.Text)
    [void](New-Label $lc (Format-Ago $script:State.LastCleanup) 200 27 $Fnt.Row $Clr.Orange 202 'MiddleRight')

    # my system
    $x0 = 434; $cw = $P.Width - $x0
    [void](New-Label $P 'My System' $x0 2 $Fnt.H2 $Clr.Text)
    [void](New-Button -Parent $P -X ($x0 + $cw - 86) -Y 0 -W 86 -H 30 -Text 'Copy' -Direct {
        $txt = ($script:HW.Keys | ForEach-Object { "{0}: {1}" -f $_, $script:HW[$_] }) -join "`r`n"
        Set-Clipboard -Value $txt
        Add-Activity 'INFO' 'System specs copied' 'Paste them anywhere'
    })
    $icons = @{ Motherboard = 0xE770; CPU = 0xE9D9; GPU = 0xE7F4; RAM = 0xE8FD; Windows = 0xE713 }
    $y = 40
    foreach ($k in $script:HW.Keys) {
        $row = New-Box $P $x0 $y $cw 50 $Clr.RowFill $Clr.RowBorder 10
        $ic = if ($icons.ContainsKey($k)) { $icons[$k] } else { 0xE946 }
        [void](New-Box $row 12 9 32 32 $null $null 8 (G $ic) $Fnt.Icon $Clr.Muted)
        [void](New-Label $row $k.ToUpper() 54 7 $Fnt.MonoXs $Clr.Muted)
        [void](New-Label $row ([string]$script:HW[$k]) 53 23 $Fnt.Row $Clr.Text ($cw - 70))
        $y += 54
    }

    # live
    [void](New-Label $P 'Live performance' $x0 ($y + 10) $Fnt.H2 $Clr.Text)
    $y += 42
    foreach ($m in @(@{ Key = 'Cpu'; Label = 'CPU LOAD' }, @{ Key = 'Ram'; Label = 'MEMORY USE' })) {
        $row = New-Box $P $x0 $y $cw 64 $Clr.RowFill $Clr.RowBorder 10
        [void](New-Label $row $m.Label 16 10 $Fnt.MonoXs $Clr.Muted)
        $val = New-Label $row '● -' 14 27 $Fnt.Value $Clr.Orange 150
        $sp = New-Object SxSpark
        $sp.Location = New-Object Drawing.Point(($cw - 236), 12)
        $sp.Size     = New-Object Drawing.Size(220, 40)
        $sp.Line     = $Clr.Orange
        $row.Controls.Add($sp)
        $script:Live["$($m.Key)Spark"] = $sp
        $script:Live["$($m.Key)Val"]   = $val
        $y += 70
    }

    # score row
    $sr = New-Box $P $x0 $y $cw 64 $Clr.RowFill $Clr.RowBorder 10
    [void](New-Label $sr 'OPTIMIZATION SCORE' 16 10 $Fnt.MonoXs $Clr.Muted)
    $stxt = if ($script:Scan) { "{0}  ·  {1}" -f $script:Scan.Value, $Ranks[(Get-RankIndex $script:Scan.Value)].Name } else { 'Scanning...' }
    [void](New-Label $sr $stxt 14 27 $Fnt.Value $Clr.Orange 260)
    [void](New-Button -Parent $sr -X ($cw - 156) -Y 14 -W 140 -H 36 -Text 'Optimize  →' -Nav 'Optimize')

    # boost bar
    $bb = New-Box $P $x0 584 $cw 76 $Clr.HotTop $Clr.OrangeLine 14
    $bb.GradientTo = $Clr.CardBottom
    [void](New-Label $bb 'One-click boost' 18 16 $Fnt.Tile $Clr.Text)
    [void](New-Label $bb 'Restore point, junk cleanup, update cache & DNS' 19 40 $Fnt.Sub $Clr.Muted 280)
    [void](New-Button -Parent $bb -X ($cw - 186) -Y 16 -W 170 -H 44 -Text 'BOOST  →' -Style 'primary' -Name 'Boosting' -Action $ActQuick -Rescan $true -Font $Fnt.BtnBig)
}

function Build-Optimize($P) {
    $g = 14; $s = $script:Scan; $pc = $script:Pc
    $sw = 400; $ow = [int][math]::Floor(($P.Width - $sw - 2 * $g) / 2)

    # score tile
    $t = New-Tile $P 0 0 $sw 320 'Optimization score' $true
    $val = if ($s) { "$($s.Value)" } else { '...' }
    [void](New-Label $t $val ($sw - 150) 4 $Fnt.Score $Clr.Orange 134 'MiddleRight')
    $ri = if ($s) { Get-RankIndex $s.Value } else { -1 }
    $ra = New-Art $t 'rank' ([int]($sw / 2 - 85)) 38 170 142
    $ra.Value  = [math]::Max(0, $ri)
    $ra.Active = ($ri -ge 0)
    $rname = if ($ri -ge 0) { $Ranks[$ri].Name.ToUpper() + ' RANK' } else { 'RANKING...' }
    [void](New-Label $t $rname 0 186 $Fnt.Tile $(if ($ri -ge 0) { $Ranks[$ri].Color } else { $Clr.Muted }) $sw 'MiddleCenter')
    $fix = if ($s -and $s.Issues.Count) { 'Top fix: ' + $s.Issues[0].Text } elseif ($s) { 'Nothing to fix - looking great' } else { 'Scanning your PC...' }
    [void](New-Label $t $fix 18 220 $Fnt.Sub $Clr.Muted ($sw - 36) 'MiddleCenter')
    [void](New-Button -Parent $t -X 18 -Y 256 -W ($sw - 36) -H 48 -Text 'BOOST  →' -Style 'primary' -Name 'Boosting' -Action $ActQuick -Rescan $true -Font $Fnt.BtnBig)

    # auto tune tile
    $t = New-Tile $P ($sw + $g) 0 $ow 320 'Auto Tune'
    if ($script:State.Tune) { [void](Add-TileBadge $t 'ACTIVE' 'ok') } else { [void](Add-TileBadge $t 'SMART' 'warn') }
    [void](New-Art $t 'glyph' 0 46 $ow 176 (G 0xE945))
    [void](New-Label $t 'Best settings for this PC, automatically' 16 228 $Fnt.Sub $Clr.Muted ($ow - 32) 'MiddleCenter')
    [void](New-Button -Parent $t -X 16 -Y 264 -W ($ow - 32) -H 40 -Text 'Open' -Style 'primary' -Nav 'AutoTune')

    # junk cleanup tile
    $t = New-Tile $P ($sw + 2 * $g + $ow) 0 $ow 320 'Junk cleanup'
    $a = New-Art $t 'switches' 6 46 ($ow - 12) 176
    if ($s) {
        [void](Add-TileBadge $t (Format-Size $s.Junk) $(if ($s.Junk -gt 500MB) { 'warn' } else { 'ok' }))
        $dirty = @(@($s.Temp, $s.Update, $s.Recycle) | Where-Object { $_ -gt 100MB }).Count
        $a.Value = 5 - $dirty
    } else { $a.Value = 3 }
    [void](New-Label $t 'Temp files, Recycle Bin, update cache' 16 228 $Fnt.Sub $Clr.Muted ($ow - 32) 'MiddleCenter')
    [void](New-Button -Parent $t -X 16 -Y 264 -W ($ow - 32) -H 40 -Text 'Open' -Nav 'DiskTools')

    # row 2
    $y2 = 334; $h2 = $P.Height - $y2
    $tw = [int][math]::Floor(($P.Width - 3 * $g) / 4)
    $bx = $h2 - 56

    # CPU boost
    $bm = Get-BoostMode
    $t = New-Tile $P 0 $y2 $tw $h2 'CPU boost'
    [void](Add-TileBadge $t (([string]$pc.CpuVendor).ToUpper()) 'info')
    $a = New-Art $t 'chip' 4 40 ($tw - 8) 178
    $a.Label  = "{0}C · {1}T" -f $pc.Cores, $pc.Threads
    $a.Active = ($bm -ge 2)
    $info = if ($bm -lt 0) { 'Not available on this PC' } else { 'Turbo boost when plugged in' }
    [void](New-Label $t $info 12 222 $Fnt.Sub $Clr.Muted ($tw - 24) 'MiddleCenter')
    $sel = if ($bm -lt 0) { -1 } elseif ($bm -eq 0) { 0 } elseif ($bm -eq 1 -or $bm -eq 3) { 1 } else { 2 }
    [void](New-Segmented -Parent $t -X 16 -Y $bx -W ($tw - 32) -H 40 -Options @('Off', 'Normal', 'Max') -Selected $sel `
        -Actions @($ActBoost0, $ActBoost1, $ActBoost2) -Names @('Setting CPU boost', 'Setting CPU boost', 'Setting CPU boost'))

    # GPU scheduling
    $hg = Get-Hags
    $t = New-Tile $P ($tw + $g) $y2 $tw $h2 'GPU scheduling'
    [void](Add-TileBadge $t ([string]$pc.GpuVendor) 'info')
    $a = New-Art $t 'fan' 4 40 ($tw - 8) 178
    $a.Active = ($hg -eq 2)
    $script:Live['Fan'] = $a
    $info = if (-not $pc.DedicatedGpu) { 'Best with a dedicated GPU' } else { 'Lower latency · restart to apply' }
    [void](New-Label $t $info 12 222 $Fnt.Sub $Clr.Muted ($tw - 24) 'MiddleCenter')
    [void](New-Segmented -Parent $t -X 16 -Y $bx -W ($tw - 32) -H 40 -Options @('Off', 'On') -Selected $(if ($hg -eq 2) { 1 } else { 0 }) `
        -Actions @($ActHagsOff, $ActHagsOn) -Names @('Turning GPU scheduling off', 'Turning GPU scheduling on'))

    # power plan
    $pp = Get-PowerPlan
    $t = New-Tile $P (2 * ($tw + $g)) $y2 $tw $h2 'Power plan'
    if ($pc.Laptop) { [void](Add-TileBadge $t 'LAPTOP' 'info') }
    [void](New-Art $t 'glyph' 0 40 $tw 178 (G 0xE7E8))
    [void](New-Label $t ("Active: " + $pp.Name) 12 222 $Fnt.Sub $Clr.Muted ($tw - 24) 'MiddleCenter')
    $psel = if ($pp.High) { 1 } elseif ($pp.Balanced) { 0 } else { -1 }
    [void](New-Segmented -Parent $t -X 16 -Y $bx -W ($tw - 32) -H 40 -Options @('Balanced', 'High') -Selected $psel `
        -Actions @($ActPowerBalanced, $ActPowerHigh) -Names @('Switching to Balanced', 'Switching to High Performance'))

    # memory
    $t = New-Tile $P (3 * ($tw + $g)) $y2 $tw $h2 'Memory'
    if ($s) { [void](Add-TileBadge $t $(if ($s.MemPct -ge 85) { 'HIGH' } else { 'HEALTHY' }) $(if ($s.MemPct -ge 85) { 'bad' } else { 'ok' })) }
    [void](New-Art $t 'ram' 4 44 ($tw - 8) 150)
    $spd = if ($script:RamSpeed) { "$($script:RamSpeed) MT/s" } else { '' }
    [void](New-Label $t ("{0} GB" -f $script:RamSize) 16 196 $Fnt.Value $Clr.Text 110)
    [void](New-Label $t $spd ($tw - 126) 201 $Fnt.Mono $Clr.Muted 110 'MiddleRight')
    $script:Live['MemInfo'] = New-Label $t '- in use' 17 226 $Fnt.Sub $Clr.Orange ($tw - 34)
    [void](New-Button -Parent $t -X 16 -Y $bx -W ($tw - 32) -H 40 -Text 'Top users' -Name 'Checking memory' -Action $ActProcesses)
}

function Build-AutoTune($P) {
    $pc = $script:Pc
    $t = New-Tile $P 0 0 420 470 'Your PC'
    [void](Add-TileBadge $t $(if ($pc.Laptop) { 'LAPTOP' } else { 'DESKTOP' }) 'info')
    $type = if ($pc.Laptop) { if ($pc.OnAC) { 'Laptop · plugged in' } else { 'Laptop · on battery' } } else { 'Desktop · always on mains power' }
    $gpuTxt = if ($pc.GpuName) { $pc.GpuName + $(if ($pc.DedicatedGpu) { '' } else { ' (integrated)' }) } else { 'Unknown' }
    $rows = @(
        @('TYPE', $type),
        @('PROCESSOR', ("{0} · {1} cores / {2} threads" -f $pc.CpuVendor, $pc.Cores, $pc.Threads)),
        @('GRAPHICS', $gpuTxt),
        @('MEMORY', ("{0} GB" -f $pc.RamGB)),
        @('SYSTEM DRIVE', $(if ($pc.Ssd) { 'SSD - fast storage' } else { $script:SysMedia })),
        @('WINDOWS', ("Build {0}" -f $pc.Build))
    )
    $y = 52
    foreach ($r in $rows) {
        [void](New-Label $t $r[0] 18 $y $Fnt.MonoXs $Clr.Muted)
        [void](New-Label $t ([string]$r[1]) 17 ($y + 16) $Fnt.Row $Clr.Text 384)
        $y += 68
    }

    $card = New-Tile $P 0 484 420 176 'Auto Tune' $true
    if ($script:State.Tune) { [void](Add-TileBadge $card 'ACTIVE' 'ok') } else { [void](Add-TileBadge $card 'NOT RUN' 'info') }
    $desc = New-Label $card 'Applies the safe settings that suit this PC. Every change is backed up and can be reverted in one click.' 17 44 $Fnt.Sub $Clr.Muted 386
    $desc.Height = 42
    [void](New-Button -Parent $card -X 16 -Y 110 -W 250 -H 48 -Text 'RUN AUTO TUNE  →' -Style 'primary' -Name 'Auto tuning' -Action $ActAutoTune -Rescan $true -Font $Fnt.BtnBig)
    [void](New-Button -Parent $card -X 278 -Y 110 -W 126 -H 48 -Text 'Revert' -Name 'Reverting Auto Tune' -Action $ActRevertTune -Rescan $true)

    $x0 = 434; $cw = $P.Width - $x0
    [void](New-Label $P 'Tuning plan for this PC' $x0 2 $Fnt.H2 $Clr.Text)
    [void](New-Label $P 'APPLY = will change  ·  SKIP = left alone, with the reason' ($x0 + 1) 27 $Fnt.Mono $Clr.Muted)
    $y = 52
    foreach ($st in @(Get-TunePlan)) {
        $tag  = if ($st.Tip) { 'TIP' } elseif ($st.Apply) { 'APPLY' } else { 'SKIP' }
        $kind = if ($tag -eq 'APPLY') { 'ok' } elseif ($tag -eq 'TIP') { 'warn' } else { 'info' }
        $k = $Kinds[$kind]
        $row = New-Box $P $x0 $y $cw 50 $Clr.RowFill $Clr.RowBorder 10
        [void](New-Box $row 12 14 58 22 $k.Fill $k.Border 5 $tag $Fnt.Badge $k.Fore)
        [void](New-Label $row $st.Title 84 6 $Fnt.Row $Clr.Text ($cw - 100))
        [void](New-Label $row $st.Why 85 27 $Fnt.Mono $Clr.Muted ($cw - 100))
        $y += 54
    }
}

function Build-ActionTiles($P, $defs, [int]$Y = 0, [int]$H = 300) {
    $g = 14; $n = $defs.Count
    $tw = [int][math]::Floor(($P.Width - ($n - 1) * $g) / $n)
    for ($i = 0; $i -lt $n; $i++) {
        $d = $defs[$i]
        $t = New-Tile $P ($i * ($tw + $g)) $Y $tw $H $d.Title ([bool]$d.Hot)
        if ($d.Badge) { [void](Add-TileBadge $t $d.Badge $d.Kind) }
        [void](New-Art $t 'glyph' 0 40 $tw 150 $d.Glyph)
        [void](New-Label $t ([string]$d.Info) 12 192 $Fnt.Row $Clr.Text ($tw - 24) 'MiddleCenter')
        $sub = if ($d.ContainsKey('Sub')) { [string]$d.Sub } else { Get-LastRun $d.Key }
        [void](New-Label $t $sub 12 216 $Fnt.Mono $Clr.Muted ($tw - 24) 'MiddleCenter')
        $by = $H - 54
        $style = if ($d.Hot) { 'primary' } else { 'dark' }
        if ($d.Seg) {
            [void](New-Segmented -Parent $t -X 16 -Y $by -W ($tw - 32) -H 40 -Options $d.Seg.Options -Selected $d.Seg.Selected `
                -Actions $d.Seg.Actions -Names $d.Seg.Names -Direct ([bool]$d.Seg.Direct))
        } elseif ($d.Nav) {
            [void](New-Button -Parent $t -X 16 -Y $by -W ($tw - 32) -H 40 -Text $d.Btn -Style $style -Nav $d.Nav)
        } elseif ($d.Direct) {
            [void](New-Button -Parent $t -X 16 -Y $by -W ($tw - 32) -H 40 -Text $d.Btn -Style $style -Direct $d.Direct -NoGate ([bool]$d.NoGate))
        } else {
            [void](New-Button -Parent $t -X 16 -Y $by -W ($tw - 32) -H 40 -Text $d.Btn -Style $style -Name $d.Name -Action $d.Action -Rescan ([bool]$d.Rescan))
        }
    }
}

function Add-SectionHeader($P, [int]$y, [string]$text) {
    [void](New-Box $P 2 ($y + 10) 8 8 $Clr.Orange $null 4)
    [void](New-Label $P $text 16 $y $Fnt.H2 $Clr.Text)
}

function Add-InfoRow($P, [int]$y, [string]$tag, [string]$kind, [string]$title, [string]$detail, [string]$right = '') {
    $k = $Kinds[$kind]
    $w = $P.Width
    $row = New-Box $P 0 $y $w 50 $Clr.RowFill $Clr.RowBorder 10
    [void](New-Box $row 12 14 62 22 $k.Fill $k.Border 5 $tag $Fnt.Badge $k.Fore)
    [void](New-Label $row $title 88 6 $Fnt.Row $Clr.Text ($w - 260))
    [void](New-Label $row $detail 89 27 $Fnt.Mono $Clr.Muted ($w - 110))
    if ($right) { [void](New-Label $row $right ($w - 170) 15 $Fnt.Mono $Clr.Muted 156 'MiddleRight') }
}

function Build-Stability($P) {
    $st = $script:Stab
    if (-not $st) {
        [void](New-Label $P 'Checking your PC''s stability...' 0 4 $Fnt.H2 $Clr.Muted)
        if (-not $script:Busy) { $null = $form.BeginInvoke([Windows.Forms.MethodInvoker]{ Update-Stability }) }
        return
    }
    $idx = $st.Index
    $rb = if ($null -eq $idx) { @('N/A', 'info') } elseif ($idx -ge 8) { @('GOOD', 'ok') } elseif ($idx -ge 5) { @('FAIR', 'warn') } else { @('POOR', 'bad') }
    $sys = [int]$st.Bsod + [int]$st.Unexpected
    $cb = if ($sys -gt 0) { @("$sys SYSTEM", 'bad') } elseif ([int]$st.AppCrashes -gt 0) { @("$($st.AppCrashes) APP", 'warn') } else { @('NONE', 'ok') }
    $db = if ($st.DiskHealth -eq 'Healthy') { @('HEALTHY', 'ok') } elseif ($st.DiskHealth -eq 'Unknown') { @('N/A', 'info') } else { @('CHECK', 'bad') }
    $pb = if ($st.PendingRestart) { @('PENDING', 'warn') } else { @('OK', 'ok') }
    $up = if ($script:Scan) { "Running for $($script:Scan.UpDays) days" } else { '' }
    $row1 = @(
        @{ Title = 'Reliability'; Glyph = (G 0xE9D9); Badge = $rb[0]; Kind = $rb[1]; Btn = 'Details'; Direct = { Start-Process perfmon.exe -ArgumentList '/rel' }; NoGate = $true
           Info = $(if ($null -ne $idx) { "$idx / 10" } else { 'Not recorded yet' }); Sub = 'Windows reliability index' },
        @{ Title = 'Crashes'; Glyph = (G 0xE7BA); Badge = $cb[0]; Kind = $cb[1]; Btn = 'View report'; NoGate = $true
           Direct = { Show-CrashDialog }
           Info = "$sys system · $($st.AppCrashes) app"; Sub = 'System: 30 days · apps: 7 days' },
        @{ Title = 'Disk health'; Glyph = (G 0xEDA2); Badge = $db[0]; Kind = $db[1]; Btn = 'Disk Tools'; Nav = 'DiskTools'; Info = $st.DiskHealth; Sub = $st.DiskDetail },
        @{ Title = 'Restart'; Glyph = (G 0xE72C); Badge = $pb[0]; Kind = $pb[1]; Btn = 'Restart'; Name = 'Restarting'; Action = $ActRestart
           Info = $(if ($st.PendingRestart) { 'Restart needed' } else { 'No restart needed' }); Sub = $up }
    )
    Build-ActionTiles $P $row1 0 300
    $su = if ($script:Scan) { "$($script:Scan.Startup) apps at sign-in" } else { 'Startup programs' }
    $row2 = @(
        @{ Title = 'Repair'; Glyph = (G 0xE90F); Badge = 'SLOW'; Kind = 'info'; Key = 'Repair'; Btn = 'Repair'; Name = 'Starting repair'; Action = $ActRepair; Info = 'DISM + SFC scan' },
        @{ Title = 'Memory test'; Glyph = (G 0xE8FD); Badge = 'RESTART'; Kind = 'info'; Key = 'MemTest'; Btn = 'Open'; Name = 'Opening memory test'; Action = $ActMemTest; Info = 'Check your RAM for errors' },
        @{ Title = 'Startup'; Glyph = (G 0xE768); Key = 'Startup'; Btn = 'Manage'; Name = 'Reading startup apps'; Action = $ActStartup; Info = $su
           Badge = $(if ($script:Scan -and $script:Scan.Startup -gt 8) { 'REVIEW' } else { 'OK' }); Kind = $(if ($script:Scan -and $script:Scan.Startup -gt 8) { 'warn' } else { 'ok' }) },
        @{ Title = 'Re-check'; Glyph = (G 0xE72C); Btn = 'Check again'; NoGate = $true; Direct = { $script:Stab = $null; Show-Page 'Stability' }; Info = 'Refresh these results'; Sub = 'Reads Windows event logs' }
    )
    Build-ActionTiles $P $row2 314 300
}

function Build-DiskTools($P) {
    $g = 14; $tw = [int][math]::Floor(($P.Width - 3 * $g) / 4)
    $vols = @(Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveType -eq 'Fixed' -and $_.DriveLetter -and $_.Size -gt 0 } | Sort-Object DriveLetter | Select-Object -First 4)
    $media = @{}
    try {
        $pds = @(Get-PhysicalDisk -ErrorAction Stop)
        foreach ($pt in @(Get-Partition -ErrorAction Stop | Where-Object { $_.DriveLetter })) {
            $pd = $pds | Where-Object { $_.DeviceId -eq "$($pt.DiskNumber)" } | Select-Object -First 1
            if ($pd) { $media["$($pt.DriveLetter)"] = "$($pd.MediaType)" }
        }
    } catch {}
    if (-not $vols.Count) { [void](New-Label $P 'No fixed drives found.' 0 4 $Fnt.H2 $Clr.Muted) }
    for ($i = 0; $i -lt $vols.Count; $i++) {
        $v = $vols[$i]; $l = [string]$v.DriveLetter
        $name = if ($v.FileSystemLabel) { $v.FileSystemLabel } else { 'Local Disk' }
        $t = New-Tile $P ($i * ($tw + $g)) 0 $tw 300 "${l}:  $name" ($l -eq $env:SystemDrive.Substring(0, 1))
        $mt = $media[$l]
        [void](Add-TileBadge $t $(if ($mt -match 'SSD|HDD') { $mt } else { 'DRIVE' }) 'info')
        $a = New-Art $t 'drive' 4 36 ($tw - 8) 110
        $a.Active = $true
        $used = $v.Size - $v.SizeRemaining
        $pct  = [int][math]::Round($used / $v.Size * 100)
        [void](New-Label $t ("{0} free" -f (Format-Size $v.SizeRemaining)) 14 152 $Fnt.Value $Clr.Text ($tw - 28))
        $col = if ($pct -ge 90) { RGB 235 70 80 } elseif ($pct -ge 75) { RGB 255 160 60 } else { $Clr.Orange }
        $fw = [int][math]::Max(10, ($tw - 32) * $pct / 100)
        $fill = New-Box $t 16 190 $fw 10 $col $null 5
        [void](New-Box $t 16 190 ($tw - 32) 10 $Clr.Track $null 5)
        $fill.BringToFront()
        [void](New-Label $t ("{0} of {1} used · {2}%" -f (Format-Size $used), (Format-Size $v.Size), $pct) 14 208 $Fnt.Mono $Clr.Muted ($tw - 28))
        [void](New-Button -Parent $t -X 16 -Y 246 -W ($tw - 32) -H 40 -Text 'Optimize' -Name "Optimizing drive ${l}:" -Action ([scriptblock]::Create("Invoke-DriveOptimize '$l'")))
    }
    $s = $script:Scan; $na = 'Scanning...'
    $row2 = @(
        @{ Title = 'Temp files'; Glyph = (G 0xE8B7); Badge = 'SAFE'; Kind = 'ok'; Key = 'Temp'; Btn = 'Clean'; Hot = $true; Rescan = $true; Name = 'Cleaning temp files'; Action = $ActTemp
           Info = $(if ($s) { "Found $(Format-Size $s.Temp)" } else { $na }) },
        @{ Title = 'Recycle Bin'; Glyph = (G 0xE74D); Badge = 'CAREFUL'; Kind = 'warn'; Key = 'Recycle'; Btn = 'Empty'; Rescan = $true; Name = 'Emptying Recycle Bin'; Action = $ActRecycle
           Info = $(if ($s) { "$($s.RecycleCount) items · $(Format-Size $s.Recycle)" } else { $na }) },
        @{ Title = 'Update cache'; Glyph = (G 0xE895); Badge = 'SAFE'; Kind = 'ok'; Key = 'Update'; Btn = 'Clear'; Rescan = $true; Name = 'Clearing update cache'; Action = $ActUpdateCache
           Info = $(if ($s) { "Found $(Format-Size $s.Update)" } else { $na }) },
        @{ Title = 'Check disk'; Glyph = (G 0xE9D9); Badge = 'SAFE'; Kind = 'ok'; Key = 'Chkdsk'; Btn = 'Scan'; Name = 'Starting disk check'; Action = $ActChkdsk
           Info = "Scan $env:SystemDrive for file errors" }
    )
    Build-ActionTiles $P $row2 314 300
}

function Build-Customize($P) {
    $w11 = ($script:Pc.Build -ge 22000)
    $row1 = @(
        (New-ToggleDef 'dark'     'Dark mode'       0xE790 'Dark apps and Windows'),
        (New-ToggleDef 'transp'   'Transparency'    0xE771 'See-through Start and taskbar'),
        (New-ToggleDef 'taskleft' 'Taskbar left'    0xE7C4 'Start button on the left' $w11)
    )
    $row2 = @(
        (New-ToggleDef 'ext'      'File extensions' 0xE8A5 'Show .exe, .png, .txt ...'),
        (New-ToggleDef 'hidden'   'Hidden files'    0xE7B3 'Show hidden files and folders'),
        (New-ToggleDef 'classic'  'Classic menu'    0xE700 'Full right-click menu (restarts Explorer)' $w11)
    )
    Build-ActionTiles $P $row1 0 300
    Build-ActionTiles $P $row2 314 300
}

function Build-GameHub($P) {
    $pc = $script:Pc
    $hg = Get-Hags
    $row1 = @(
        (New-ToggleDef 'gamemode' 'Game Mode'  0xE7FC 'Prioritises the game in focus'),
        (New-ToggleDef 'dvr'      'Recording'  0xE714 'Xbox Game Bar background capture'),
        (New-ToggleDef 'mouseacc' 'Mouse accel' 0xE962 'Off = raw 1:1 aim'),
        @{ Title = 'GPU scheduling'; Glyph = (G 0xE7F4); Badge = [string]$pc.GpuVendor; Kind = 'info'
           Info = $(if ($pc.DedicatedGpu) { 'Lower input latency' } else { 'Best with a dedicated GPU' }); Sub = $(if ($hg -eq 2) { 'Currently: On · restart to apply changes' } else { 'Currently: Off · restart to apply changes' })
           Seg = @{ Options = @('Off', 'On'); Selected = $(if ($hg -eq 2) { 1 } else { 0 }); Actions = @($ActHagsOff, $ActHagsOn); Names = @('Turning GPU scheduling off', 'Turning GPU scheduling on') } }
    )
    $ln = $script:Launchers; $oc = $script:OcTools
    $pp = Get-PowerPlan
    $row2 = @(
        @{ Title = 'Launchers'; Glyph = (G 0xE7FC); Badge = $(if ($ln.Count) { "$($ln.Count) FOUND" } else { 'NONE' }); Kind = $(if ($ln.Count) { 'ok' } else { 'info' })
           Info = $(if ($ln.Count) { ($ln.Keys | Sort-Object) -join ', ' } else { 'No game launchers found' }); Sub = 'Steam, Epic, Battle.net, EA, Riot ...'
           Btn = 'Launch'; Direct = { if ($script:Launchers.Count) { Show-ShortcutMenu $script:Launchers 'Game Hub' } else { Add-Activity 'INFO' 'No game launchers found' 'Install Steam, Epic or another launcher and reopen SYNTAX' } } },
        @{ Title = 'Network'; Glyph = (G 0xE774); Badge = 'SAFE'; Kind = 'ok'; Key = 'Dns'; Btn = 'Flush DNS'; Name = 'Flushing DNS'; Action = $ActDns; Info = 'Clear stale lookups' },
        @{ Title = 'OC tools'; Glyph = (G 0xE9D9); Badge = $(if ($oc.Count) { "$($oc.Count) FOUND" } else { 'NONE' }); Kind = $(if ($oc.Count) { 'ok' } else { 'info' })
           Info = $(if ($oc.Count) { ($oc.Keys | Sort-Object) -join ', ' } else { 'None installed' }); Key = 'Oc'; Btn = 'Open'; Direct = $OpenOcTools },
        @{ Title = 'Power plan'; Glyph = (G 0xE7E8); Info = "Active: $($pp.Name)"; Sub = $(if ($pc.Laptop) { 'Laptop - High uses more battery' } else { 'High keeps the CPU ready' })
           Seg = @{ Options = @('Balanced', 'High'); Selected = $(if ($pp.High) { 1 } elseif ($pp.Balanced) { 0 } else { -1 }); Actions = @($ActPowerBalanced, $ActPowerHigh); Names = @('Switching to Balanced', 'Switching to High Performance') } }
    )
    Build-ActionTiles $P $row1 0 300
    Build-ActionTiles $P $row2 314 300
}

function Build-Restore($P) {
    $rps = @()
    try { $rps = @(Get-ComputerRestorePoint -ErrorAction Stop | Sort-Object SequenceNumber -Descending) } catch {}
    $last = if ($rps.Count) { [Management.ManagementDateTimeConverter]::ToDateTime($rps[0].CreationTime) } else { $null }
    $tuned = [bool]$script:State.Tune
    $defs = @(
        @{ Title = 'Restore point'; Glyph = (G 0xEA18); Badge = 'SAFE'; Kind = 'ok'; Key = 'Restore'; Btn = 'Create'; Hot = $true; Rescan = $true; Name = 'Creating restore point'; Action = $ActRestorePoint
           Info = $(if ($last) { 'Last: ' + (Format-Ago $last) } else { 'None yet' }) },
        @{ Title = 'System Restore'; Glyph = (G 0xE777); Badge = 'WINDOWS'; Kind = 'info'; Btn = 'Open'; Info = "$($rps.Count) restore points"; Sub = 'Roll your PC back to a point'
           Direct = { Start-Process rstrui.exe; Add-Activity 'INFO' 'System Restore opened' 'Pick a restore point to roll your PC back' } },
        @{ Title = 'Auto Tune'; Glyph = (G 0xE945); Badge = $(if ($tuned) { 'ACTIVE' } else { 'NOT RUN' }); Kind = $(if ($tuned) { 'ok' } else { 'info' }); Btn = 'Revert'
           Name = 'Reverting Auto Tune'; Action = $ActRevertTune; Rescan = $true; Info = $(if ($tuned) { 'Tuned settings applied' } else { 'Nothing to revert' }); Sub = 'Undo every Auto Tune change' }
    )
    Build-ActionTiles $P $defs 0 300
    Add-SectionHeader $P 314 'Your restore points'
    if (-not $rps.Count) {
        [void](New-Label $P 'No restore points yet - create one above before making big changes.' 2 352 $Fnt.Sub $Clr.Muted)
        return
    }
    $y = 348
    foreach ($rp in ($rps | Select-Object -First 5)) {
        $dt = [Management.ManagementDateTimeConverter]::ToDateTime($rp.CreationTime)
        Add-InfoRow $P $y 'SAVED' 'ok' ([string]$rp.Description) ($dt.ToString('ddd d MMM yyyy, HH:mm')) (Format-Ago $dt)
        $y += 58
    }
}

function Build-Help($P) {
    $hasDiscord = ($DiscordInvite -match '^https://')
    $licTxt = if ($script:Licensed) { if ($script:License.Expiry) { 'Valid until ' + $script:License.Expiry.ToString('d MMM yyyy') } else { 'Lifetime license' } } else { 'No license yet' }
    $defs = @(
        @{ Title = 'Activity log'; Glyph = (G 0xE81C); Btn = 'Open log'; NoGate = $true; Info = 'Everything SYNTAX has done'; Sub = 'Saved on this PC'
           Direct = { Dump-Errors; if (Test-Path $LogFile) { Start-Process notepad.exe -ArgumentList "`"$LogFile`"" } } },
        @{ Title = 'Updates'; Glyph = (G 0xE895); Badge = "v$AppVersion"; Kind = 'info'; Btn = 'Check now'; NoGate = $true; Direct = { Check-Updates }
           Info = $(if ($UpdateBaseUrl -match '^https://') { 'Auto-update is set up' } else { 'Auto-update not set up' }); Sub = 'New versions install on launch' },
        @{ Title = 'License'; Glyph = (G 0xE8D7); Badge = $(if ($script:Licensed) { 'ACTIVE' } else { 'LOCKED' }); Kind = $(if ($script:Licensed) { 'ok' } else { 'warn' })
           Btn = 'Manage'; NoGate = $true; Direct = { Show-Activate }; Info = $licTxt; Sub = "Signed in as $($script:User)" },
        @{ Title = 'Self-test'; Glyph = (G 0xE9D9); Badge = 'CHECK'; Kind = 'info'; Btn = 'Run test'; NoGate = $true; Info = 'Check every feature works'; Sub = 'Results appear in Activity'
           Direct = { if (-not $script:Busy) { Set-Busy $true 'Running self-test'; try { Invoke-SelfTest } finally { Set-Busy $false } } } },
        @{ Title = 'Support'; Glyph = (G 0xE8BD); Btn = $(if ($hasDiscord) { 'Open Discord' } else { 'Not set up' }); NoGate = $true
           Direct = { if ($DiscordInvite -match '^https://') { Start-Process $DiscordInvite } }; Info = 'Questions? Ask on Discord'; Sub = 'Help from the SYNTAX team' }
    )
    Build-ActionTiles $P $defs 0 300
    Add-SectionHeader $P 314 'Good to know'
    $faq = @(
        @('Is SYNTAX safe?', 'It only uses built-in Windows tools and settings, logs every action, and Auto Tune backs up what it changes.'),
        @('Does it overclock?', 'No. CPU boost and GPU scheduling are Windows settings. For real overclocking use OC tools in Game Hub.'),
        @('How do I undo something?', 'Restore tab: revert Auto Tune, or roll back with a restore point. Toggles switch back with one click.'),
        @('Why is my score low?', 'Optimize shows the top fix. Most points come from junk files, long uptime, startup apps and restore points.'),
        @('Why restart?', 'GPU scheduling and some Windows updates only take effect after a restart.')
    )
    $y = 348
    foreach ($f in $faq) { Add-InfoRow $P $y 'FAQ' 'warn' $f[0] $f[1]; $y += 58 }
}

function Build-Settings($P) {
    $rem = [bool]$script:Accounts.Remember
    $au  = ($script:State.AutoUpdate -ne $false)
    $licTxt = if ($script:Licensed) { if ($script:License.Expiry) { 'Expires ' + $script:License.Expiry.ToString('d MMM yyyy') } else { 'Lifetime license' } } else { 'No license' }
    $defs = @(
        @{ Title = 'Account'; Glyph = (G 0xE77B); Badge = $(if ($script:Licensed) { 'ACTIVE' } else { 'LOCKED' }); Kind = $(if ($script:Licensed) { 'ok' } else { 'warn' })
           Info = $script:User; Sub = $licTxt; Btn = 'License'; NoGate = $true; Direct = { Show-Activate } },
        @{ Title = 'Stay signed in'; Glyph = (G 0xE72E); Badge = $(if ($rem) { 'ON' } else { 'OFF' }); Kind = $(if ($rem) { 'ok' } else { 'info' }); Info = 'Skip the login screen'; Sub = 'On this PC only'
           Seg = @{ Options = @('Off', 'On'); Selected = $(if ($rem) { 1 } else { 0 }); Direct = $true
                    Actions = @({ $script:Accounts.Remember = $null; Save-Accounts; Add-Activity 'DONE' 'Stay signed in: Off' 'You will see the login screen next time'; Refresh-Page },
                                { $script:Accounts.Remember = $script:User; Save-Accounts; Add-Activity 'DONE' 'Stay signed in: On' 'SYNTAX opens straight to your dashboard'; Refresh-Page }) } },
        @{ Title = 'Auto-update'; Glyph = (G 0xE895); Badge = $(if ($au) { 'ON' } else { 'OFF' }); Kind = $(if ($au) { 'ok' } else { 'info' }); Info = "Version $AppVersion"; Sub = 'Checks when SYNTAX opens'
           Seg = @{ Options = @('Off', 'On'); Selected = $(if ($au) { 1 } else { 0 }); Direct = $true
                    Actions = @({ $script:State.AutoUpdate = $false; Save-State; Add-Activity 'DONE' 'Auto-update: Off' 'Use Help > Check now to update manually'; Refresh-Page },
                                { $script:State.AutoUpdate = $true; Save-State; Add-Activity 'DONE' 'Auto-update: On' 'New versions install when SYNTAX opens'; Refresh-Page }) } },
        @{ Title = 'Data'; Glyph = (G 0xE8B7); Info = 'Logs, settings, accounts'; Sub = $LogDir; Btn = 'Open folder'; NoGate = $true
           Direct = { Start-Process explorer.exe -ArgumentList "`"$LogDir`"" } },
        @{ Title = 'Sign out'; Glyph = (G 0xE7E8); Info = "Signed in as $($script:User)"; Sub = 'Back to the login screen'; Btn = 'Sign out'; NoGate = $true; Direct = { Invoke-SignOut } }
    )
    Build-ActionTiles $P $defs 0 300
    Build-ThemePanel $P 314
}

function Build-ThemePanel($P, [int]$y) {
    if (-not $script:PendingTheme) { $script:PendingTheme = @{ Accent = $ThemePref.Accent; Bg = $ThemePref.Bg; Glow = [bool]$ThemePref.Glow } }
    $pt = $script:PendingTheme
    $box = New-Tile $P 0 $y $P.Width ($P.Height - $y) 'Theme'
    $changed = ($pt.Accent -ne $ThemePref.Accent) -or ($pt.Bg -ne $ThemePref.Bg) -or ([bool]$pt.Glow -ne [bool]$ThemePref.Glow)
    $msg = if ($changed) { 'Unsaved changes - click Apply theme (SYNTAX restarts for a second)' } else { 'Pick an accent colour and background, then apply' }
    [void](New-Label $box $msg 17 38 $Fnt.Sub $(if ($changed) { Hex $pt.Accent } else { $Clr.Muted }))

    [void](New-Label $box 'ACCENT' 18 72 $Fnt.MonoXs $Clr.Muted)
    $i = 0
    foreach ($name in $Accents.Keys) {
        $hx = $Accents[$name]
        $sel = ($hx -eq $pt.Accent)
        $sw = New-Box $box (16 + $i * 48) 90 36 36 (Hex $hx) $(if ($sel) { $Clr.Text } else { $null }) 18 $(if ($sel) { G 0xE73E } else { '' }) $Fnt.Icon (RGB 20 14 10)
        $sw.Hoverable = $true; $sw.HoverBorder = $Clr.Text
        $sw.Cursor = [Windows.Forms.Cursors]::Hand
        $sw.Tag = $hx
        $sw.Add_Click({ param($snd, $ev) $script:PendingTheme.Accent = [string]$snd.Tag; Refresh-Page })
        $i++
    }
    $accName = $Accents.Keys | Where-Object { $Accents[$_] -eq $pt.Accent } | Select-Object -First 1
    [void](New-Label $box ([string]$accName) (22 + $i * 48) 98 $Fnt.Row $Clr.Text)

    [void](New-Label $box 'BACKGROUND' 18 144 $Fnt.MonoXs $Clr.Muted)
    $j = 0
    foreach ($bn in @('Ember', 'Midnight', 'Graphite')) {
        $pl = $Palettes[$bn]
        $sel = ($pt.Bg -eq $bn)
        $card = New-Box $box (16 + $j * 196) 162 184 66 $pl.CardTop $(if ($sel) { Hex $pt.Accent } else { $pl.CardBorder }) 10
        $card.GradientTo = $pl.Base
        $card.Hoverable = $true; $card.HoverBorder = Hex $pt.Accent
        $card.Tag = $bn
        [void](New-Label $card $bn 14 12 $Fnt.Row $pl.Text)
        [void](New-Label $card $BgDesc[$bn] 15 36 $Fnt.Mono $pl.Muted 160)
        foreach ($ctl in @($card) + @($card.Controls)) {
            $ctl.Cursor = [Windows.Forms.Cursors]::Hand
            $ctl.Add_Click({ param($snd, $ev) $t = if ($snd -is [SxBox]) { $snd.Tag } else { $snd.Parent.Tag }; $script:PendingTheme.Bg = [string]$t; Refresh-Page })
        }
        $j++
    }

    [void](New-Label $box 'GLOW EFFECTS' 630 144 $Fnt.MonoXs $Clr.Muted)
    [void](New-Segmented -Parent $box -X 628 -Y 162 -W ($box.Width - 644) -H 40 -Options @('Off', 'On') -Selected $(if ($pt.Glow) { 1 } else { 0 }) -Direct $true `
        -Actions @({ $script:PendingTheme.Glow = $false; Refresh-Page }, { $script:PendingTheme.Glow = $true; Refresh-Page }))

    [void](New-Button -Parent $box -X 16 -Y ($box.Height - 62) -W 220 -H 44 -Text 'Apply theme  →' -Style 'primary' -Font $Fnt.BtnBig -NoGate $true -Direct { Apply-Theme })
    [void](New-Button -Parent $box -X 248 -Y ($box.Height - 62) -W 180 -H 44 -Text 'Reset to default' -NoGate $true `
        -Direct { $script:PendingTheme = @{ Accent = 'FF7A1A'; Bg = 'Ember'; Glow = $true }; Refresh-Page })
}

function Apply-Theme {
    $pt = $script:PendingTheme
    if (-not $pt) { return }
    $script:State.Theme  = @{ Accent = [string]$pt.Accent; Bg = [string]$pt.Bg; Glow = [bool]$pt.Glow }
    $script:State.Resume = @{ User = $script:User; At = (Get-Date).ToString('o') }
    Save-State
    Write-FileLog "Theme changed: accent $($pt.Accent), background $($pt.Bg), glow $($pt.Glow)"
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`""
    $form.Close()
}

function Build-Cleanup($P) {
    $s = $script:Scan
    $na = 'Scanning...'
    $defs = @(
        @{ Title = 'Temp files';   Glyph = (G 0xE8B7); Badge = 'SAFE';      Kind = 'ok';   Key = 'Temp';    Btn = 'Clean';  Hot = $true;  Rescan = $true; Name = 'Cleaning temp files';   Action = $ActTemp
           Info = $(if ($s) { "Found $(Format-Size $s.Temp)" } else { $na }) },
        @{ Title = 'Recycle Bin';  Glyph = (G 0xE74D); Badge = 'PERMANENT'; Kind = 'warn'; Key = 'Recycle'; Btn = 'Empty';  Rescan = $true; Name = 'Emptying Recycle Bin';  Action = $ActRecycle
           Info = $(if ($s) { "$($s.RecycleCount) items · $(Format-Size $s.Recycle)" } else { $na }) },
        @{ Title = 'Update cache'; Glyph = (G 0xE895); Badge = 'SAFE';      Kind = 'ok';   Key = 'Update';  Btn = 'Clear';  Rescan = $true; Name = 'Clearing update cache'; Action = $ActUpdateCache
           Info = $(if ($s) { "Found $(Format-Size $s.Update)" } else { $na }) },
        @{ Title = 'DNS cache';    Glyph = (G 0xE774); Badge = 'SAFE';      Kind = 'ok';   Key = 'Dns';     Btn = 'Flush';  Name = 'Flushing DNS'; Action = $ActDns
           Info = 'Fixes stale lookups' }
    )
    Build-ActionTiles $P $defs
    Add-ActivitySection $P 314 5
}

function Build-Tools($P) {
    $s = $script:Scan
    $rp = if (-not $s) { 'Scanning...' } elseif ($s.RestoreDays -lt 0) { 'None yet' } elseif ($s.RestoreDays -eq 0) { 'Last: today' } else { "Last: $($s.RestoreDays)d ago" }
    $su = if ($s) { "$($s.Startup) at sign-in" } else { 'Scanning...' }
    $sk = if ($s -and $s.Startup -gt 8) { @('REVIEW', 'warn') } else { @('OK', 'ok') }
    $dt = if ($s) { "$(Format-Size $s.DiskFree) free" } else { $env:SystemDrive }
    $oc = $script:OcTools
    $ocInfo  = if ($oc.Count) { ($oc.Keys | Sort-Object) -join ', ' } else { 'None installed' }
    $ocBadge = if ($oc.Count) { @("$($oc.Count) FOUND", 'ok') } else { @('NONE', 'info') }
    $defs = @(
        @{ Title = 'Restore';  Glyph = (G 0xEA18); Badge = 'SAFE';         Kind = 'ok';   Key = 'Restore'; Btn = 'Create';   Hot = $true; Rescan = $true; Name = 'Creating restore point'; Action = $ActRestorePoint; Info = $rp },
        @{ Title = 'Repair';   Glyph = (G 0xE90F); Badge = 'SLOW';         Kind = 'info'; Key = 'Repair';  Btn = 'Repair';   Name = 'Starting repair'; Action = $ActRepair; Info = 'DISM + SFC scan' },
        @{ Title = 'Startup';  Glyph = (G 0xE768); Badge = $sk[0];         Kind = $sk[1]; Key = 'Startup'; Btn = 'Manage';   Name = 'Reading startup apps'; Action = $ActStartup; Info = $su },
        @{ Title = 'Drives';   Glyph = (G 0xEDA2); Badge = $script:SysMedia; Kind = 'info'; Key = 'Drives'; Btn = 'Optimize'; Name = 'Optimizing drives'; Action = $ActDrives; Info = $dt },
        @{ Title = 'OC tools'; Glyph = (G 0xE9D9); Badge = $ocBadge[0];    Kind = $ocBadge[1]; Key = 'Oc';  Btn = 'Open';     Direct = $OpenOcTools; Info = $ocInfo }
    )
    Build-ActionTiles $P $defs
    Add-ActivitySection $P 314 5
}

function Build-Activity($P) {
    $script:Unseen = 0
    Update-Badges
    Add-ActivitySection $P 0 10
}

function Set-NavSelected([string]$page) {
    foreach ($n in $script:NavItems) {
        $target = if ($NavParent.ContainsKey($page)) { $NavParent[$page] } else { $page }
        if ($n.Tag -is [string] -and $n.Tag -eq $target) {
            $n.Fill = $Clr.NavSel; $n.Border = $Clr.OrangeLine; $n.Accent = $true
            $n.ForeColor = $Clr.Orange; $n.IconColor = $Clr.Orange
        } else {
            $n.Fill = [Drawing.Color]::Transparent; $n.Border = [Drawing.Color]::Transparent; $n.Accent = $false
            $n.ForeColor = $Clr.Muted; $n.IconColor = [Drawing.Color]::Empty
        }
        $n.Invalidate()
    }
    $actRow.Fill = if ($page -eq 'Activity') { $Clr.NavSel } else { $Clr.Panel }
    $actRow.Invalidate()
}

function Show-Page([string]$page) {
    $script:CurrentPage   = $page
    $script:ActPanel      = $null
    $script:Live          = @{}
    $script:ActionButtons.Clear()
    $pagePanel.SuspendLayout()
    $old = @($pagePanel.Controls)
    $pagePanel.Controls.Clear()
    foreach ($ctl in $old) { $ctl.Dispose() }

    $hdrTitle.Text = $PageTitles[$page]
    switch ($page) {
        'Home'     { Build-Home $pagePanel }
        'Optimize' { Build-Optimize $pagePanel }
        'Cleanup'  { Build-Cleanup $pagePanel }
        'Tools'    { Build-Tools $pagePanel }
        'Activity' { Build-Activity $pagePanel }
        'AutoTune' { Build-AutoTune $pagePanel }
        'Stability' { Build-Stability $pagePanel }
        'DiskTools' { Build-DiskTools $pagePanel }
        'Customize' { Build-Customize $pagePanel }
        'GameHub'   { Build-GameHub $pagePanel }
        'Restore'   { Build-Restore $pagePanel }
        'Help'      { Build-Help $pagePanel }
        'Settings'  { Build-Settings $pagePanel }
    }
    $pagePanel.ResumeLayout()
    Set-NavSelected $page
    if ($script:Busy) {
        foreach ($b in $script:ActionButtons) { $b.Enabled = $false }
        Set-HeaderStatus $hdrStatus.Text $Clr.Orange (G 0xE895)
    } else { Set-Idle }
    Update-Live
}

# ---------------------------------------------------------------- licensing
$LicenseEpoch = [datetime]'2026-01-01'
$B32 = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'

function ConvertFrom-B32([string]$text) {
    $out = New-Object 'System.Collections.Generic.List[byte]'
    $buf = 0; $bits = 0
    foreach ($ch in $text.ToCharArray()) {
        $v = $B32.IndexOf($ch)
        if ($v -lt 0) { return $null }
        $buf = (($buf -shl 5) -bor $v) -band 0xFFFF
        $bits += 5
        if ($bits -ge 8) { $bits -= 8; $out.Add([byte](($buf -shr $bits) -band 0xFF)) }
    }
    return , $out.ToArray()
}

function Test-LicenseKey([string]$user, [string]$key) {
    if (-not $key -or -not $key.Trim()) { return @{ Valid = $false; Error = 'Paste your license key first' } }
    if ($LicensePublicKey -notmatch '^[A-Za-z0-9+/=]{40,}$') { return @{ Valid = $false; Error = 'This copy of SYNTAX has not been set up for licenses yet' } }
    $raw = ($key.ToUpperInvariant() -replace '[^A-Z0-9]', '')
    if ($raw.Length -eq 112 -and $raw.StartsWith('SYNTAX')) { $raw = $raw.Substring(6) }
    $bytes = ConvertFrom-B32 $raw
    if (-not $bytes -or $bytes.Length -ne 66) { return @{ Valid = $false; Error = "That doesn't look like a SYNTAX license key" } }
    $days = [int]$bytes[0] + 256 * [int]$bytes[1]
    $exp  = if ($days -eq 0) { 'lifetime' } else { $LicenseEpoch.AddDays($days).ToString('yyyyMMdd') }
    $payload = [Text.Encoding]::UTF8.GetBytes("SYNTAX|v1|$($user.ToLowerInvariant())|$exp")
    $sig = New-Object byte[] 64
    [Array]::Copy($bytes, 2, $sig, 0, 64)
    $ok = $false
    try {
        $ck = [Security.Cryptography.CngKey]::Import([Convert]::FromBase64String($LicensePublicKey), [Security.Cryptography.CngKeyBlobFormat]::EccPublicBlob)
        $ec = New-Object Security.Cryptography.ECDsaCng($ck)
        $ec.HashAlgorithm = [Security.Cryptography.CngAlgorithm]::Sha256
        $ok = $ec.VerifyData($payload, $sig)
        $ec.Dispose(); $ck.Dispose()
    } catch { $ok = $false }
    if (-not $ok) { return @{ Valid = $false; Error = "This key isn't valid for the account '$user'" } }
    if ($days -gt 0) {
        $d = $LicenseEpoch.AddDays($days)
        if ($d -lt (Get-Date).Date) { return @{ Valid = $false; Error = "This key expired on $($d.ToString('d MMM yyyy'))" } }
        return @{ Valid = $true; Expiry = $d }
    }
    return @{ Valid = $true; Expiry = $null }
}

# ---------------------------------------------------------------- local accounts
$AccountsFile = Join-Path $LogDir 'accounts.json'

function Load-Accounts {
    $a = @{ Users = @{}; Remember = $null }
    try {
        if (Test-Path -LiteralPath $AccountsFile) {
            $raw = Get-Content -LiteralPath $AccountsFile -Raw | ConvertFrom-Json
            if ($raw.Remember) { $a.Remember = [string]$raw.Remember }
            if ($raw.Users) {
                foreach ($pr in $raw.Users.PSObject.Properties) {
                    $u = @{}
                    foreach ($q in $pr.Value.PSObject.Properties) { $u[$q.Name] = $q.Value }
                    $a.Users[$pr.Name] = $u
                }
            }
        }
    } catch {}
    return $a
}

function Save-Accounts {
    try { $script:Accounts | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $AccountsFile -Encoding UTF8 } catch {}
}

function New-Salt {
    $b = New-Object byte[] 16
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($b); $rng.Dispose()
    return [Convert]::ToBase64String($b)
}

function Get-PwHash([string]$pw, [string]$saltB64) {
    $d = [Security.Cryptography.Rfc2898DeriveBytes]::new($pw, [Convert]::FromBase64String($saltB64), 100000)
    $h = [Convert]::ToBase64String($d.GetBytes(32))
    $d.Dispose()
    return $h
}

# ---------------------------------------------------------------- form widgets
$FieldBg     = $Clr.Panel
$FieldBorder = $Clr.BtnBorder
$ErrColor    = RGB 255 110 120

function New-Field {
    param($Parent, [int]$X, [int]$Y, [int]$W, [string]$Glyph, [bool]$Password = $false)
    $box = New-Box $Parent $X $Y $W 44 $FieldBg $FieldBorder 9
    [void](New-Box $box 10 10 24 24 $null $null 0 $Glyph $Fnt.Icon $Clr.Muted)
    $tb = New-Object Windows.Forms.TextBox
    $tb.BorderStyle = 'None'
    $tb.BackColor   = $FieldBg
    $tb.ForeColor   = $Clr.Text
    $tb.Font        = $Fnt.Field
    $tb.Location    = New-Object Drawing.Point(42, 12)
    $tb.Width       = $W - $(if ($Password) { 84 } else { 56 })
    if ($Password) { $tb.UseSystemPasswordChar = $true }
    $tb.Tag = $box
    $box.Controls.Add($tb)
    $tb.Add_Enter({ param($s, $e) $s.Tag.Border = $Clr.OrangeLine; $s.Tag.Invalidate() })
    $tb.Add_Leave({ param($s, $e) $s.Tag.Border = $FieldBorder; $s.Tag.Invalidate() })
    $box.Tag = $tb
    $box.Add_Click({ param($s, $e) [void]$s.Tag.Focus() })
    if ($Password) {
        $eye = New-Box $box ($W - 38) 10 26 24 $null $null 4 (G 0xE7B3) $Fnt.Icon $Clr.Muted
        $eye.Hoverable = $true; $eye.HoverFill = $Clr.BtnHover
        $eye.Cursor = [Windows.Forms.Cursors]::Hand
        $eye.Tag = $tb
        $eye.Add_Click({ param($s, $e) $s.Tag.UseSystemPasswordChar = -not $s.Tag.UseSystemPasswordChar; $s.ForeColor = $(if ($s.Tag.UseSystemPasswordChar) { $Clr.Muted } else { $Clr.Orange }) })
    }
    return $tb
}

function New-Link {
    param($Parent, [string]$Text, [int]$X, [int]$Y, $Color, [scriptblock]$OnClick, [int]$W = 0, [string]$Align = '')
    $l = New-Label $Parent $Text $X $Y $Fnt.Link $Color $W $Align
    $l.Cursor = [Windows.Forms.Cursors]::Hand
    $l.Tag = @{ Base = $Color; Click = $OnClick }
    $l.Add_MouseEnter({ param($s, $e) $s.ForeColor = $Clr.OrangeHi })
    $l.Add_MouseLeave({ param($s, $e) $s.ForeColor = $s.Tag.Base })
    $l.Add_Click({ param($s, $e) & $s.Tag.Click })
    return $l
}

function Update-Check($cb) {
    if ($cb.Tag.Checked) { $cb.Fill = $Clr.Orange; $cb.Border = $Clr.Orange; $cb.Text = (G 0xE73E) }
    else { $cb.Fill = [Drawing.Color]::Transparent; $cb.Border = $Clr.BtnBorder; $cb.Text = '' }
    $cb.Invalidate()
}

function New-Check($Parent, [int]$X, [int]$Y, [string]$Text, [bool]$Checked) {
    $cb = New-Box $Parent $X $Y 18 18 $null $null 4 '' $Fnt.IconSm $Clr.OnOrange
    $cb.Tag = @{ Checked = $Checked }
    $cb.Cursor = [Windows.Forms.Cursors]::Hand
    Update-Check $cb
    $cb.Add_Click({ param($s, $e) $s.Tag.Checked = -not $s.Tag.Checked; Update-Check $s })
    $l = New-Label $Parent $Text ($X + 26) ($Y - 1) $Fnt.Sub $Clr.Text
    $l.Cursor = [Windows.Forms.Cursors]::Hand
    $l.Tag = $cb
    $l.Add_Click({ param($s, $e) $s.Tag.Tag.Checked = -not $s.Tag.Tag.Checked; Update-Check $s.Tag })
    return $cb
}

function New-TitleBar($dlg, [string]$title, [bool]$withMin = $true) {
    $w = $dlg.ClientSize.Width
    $lg = New-Art $dlg 'emblem' 10 10 40 28
    $lg.Glowing = $false
    $tl = New-Label $dlg $title 50 14 $Fnt.Nav $Clr.Text
    foreach ($ctl in @($lg, $tl)) { $ctl.Add_MouseDown({ param($s, $e) if ($e.Button -eq 'Left') { $s.FindForm().Drag() } }) }
    $dlg.Add_MouseDown({ param($s, $e) if ($e.Button -eq 'Left' -and $e.Y -lt 48) { $s.Drag() } })
    if ($withMin) {
        $mn = New-Box $dlg ($w - 82) 8 36 30 $null $null 6 '' $null $Clr.Muted
        $mn.Icon = G 0xE921; $mn.IconFont = $Fnt.Icon; $mn.Hoverable = $true; $mn.HoverFill = $Clr.BtnHover
        $mn.Add_Click({ param($s, $e) $s.FindForm().WindowState = 'Minimized' })
    }
    $cl = New-Box $dlg ($w - 44) 8 36 30 $null $null 6 '' $null $Clr.Muted
    $cl.Icon = G 0xE8BB; $cl.IconFont = $Fnt.Icon; $cl.Hoverable = $true; $cl.HoverFill = $Clr.CloseHover
    $cl.Add_Click({ param($s, $e) $s.FindForm().Close() })
}

function Center-Pair($a, $b, [int]$width) {
    $total = $a.Width + 6 + $b.Width
    $a.Left = [int](($width - $total) / 2)
    $b.Left = $a.Right + 6
}

# ---------------------------------------------------------------- login window
function Clear-LoginPanel {
    $old = @($script:LgPanel.Controls)
    $script:LgPanel.Controls.Clear()
    foreach ($ctl in $old) { $ctl.Dispose() }
}

function Add-EnterKey($boxes, [scriptblock]$onEnter) {
    foreach ($tb in $boxes) {
        $tb.Tag.Tag = $tb
        $tb.Add_KeyDown({ param($s, $e) if ($e.KeyCode -eq 'Return') { $e.SuppressKeyPress = $true; & $script:LgEnter } })
    }
    $script:LgEnter = $onEnter
}

function Build-SignIn([string]$prefill = '') {
    Clear-LoginPanel
    $P = $script:LgPanel
    $script:LgTitle.Text = 'Welcome back'
    $script:LgSub.Text   = 'Sign in to the Syntax console'
    [void](New-Label $P 'USERNAME' 28 0 $Fnt.MonoXs $Clr.Muted)
    $u = New-Field $P 24 18 332 (G 0xE77B)
    [void](New-Label $P 'PASSWORD' 28 76 $Fnt.MonoXs $Clr.Muted)
    $pw = New-Field $P 24 94 332 (G 0xE72E) $true
    $rem = New-Check $P 26 154 'Remember me' $true
    [void](New-Link $P 'Forgot password?' 196 153 $Clr.Orange { Invoke-ForgotPassword } 160 'MiddleRight')
    $err = New-Label $P '' 24 182 $Fnt.Sub $ErrColor 332 'MiddleCenter'
    $script:Lg = @{ User = $u; Pw = $pw; Remember = $rem; Err = $err }
    [void](New-Button -Parent $P -X 24 -Y 210 -W 332 -H 48 -Text 'Login  →' -Style 'primary' -Font $Fnt.BtnBig -NoGate $true -Direct { Submit-SignIn })
    $y = 276
    if ($DiscordInvite -match '^https://') {
        [void](New-Line $P 24 ($y + 9) 118 1)
        [void](New-Label $P 'OR' 0 $y $Fnt.MonoXs $Clr.Muted 380 'MiddleCenter')
        [void](New-Line $P 238 ($y + 9) 118 1)
        $db = New-Button -Parent $P -X 24 -Y ($y + 26) -W 332 -H 42 -Text 'Get a license on Discord' -NoGate $true -Direct { Start-Process $DiscordInvite }
        $db.Icon = G 0xE8BD; $db.IconFont = $Fnt.Icon; $db.IconColor = RGB 140 150 255; $db.PadLeft = 86
        $y += 80
    }
    $f1 = New-Label $P "Don't have an account?" 0 ($y + 16) $Fnt.Sub $Clr.Muted
    $f2 = New-Link $P 'Create one  →' 0 ($y + 16) $Clr.Orange { Build-CreateAccount }
    Center-Pair $f1 $f2 380
    Add-EnterKey @($u, $pw) { Submit-SignIn }
    if ($prefill) { $u.Text = $prefill }
    $script:LgForm.ActiveControl = $(if ($u.Text) { $pw } else { $u })
}

function Build-CreateAccount([string]$prefill = '') {
    Clear-LoginPanel
    $P = $script:LgPanel
    $script:LgTitle.Text = 'Create account'
    $script:LgSub.Text   = 'Set up your Syntax login on this PC'
    [void](New-Label $P 'USERNAME' 28 0 $Fnt.MonoXs $Clr.Muted)
    $u = New-Field $P 24 18 332 (G 0xE77B)
    [void](New-Label $P 'PASSWORD' 28 76 $Fnt.MonoXs $Clr.Muted)
    $pw = New-Field $P 24 94 332 (G 0xE72E) $true
    [void](New-Label $P 'CONFIRM PASSWORD' 28 152 $Fnt.MonoXs $Clr.Muted)
    $pw2 = New-Field $P 24 170 332 (G 0xE72E) $true
    $err = New-Label $P '' 24 222 $Fnt.Sub $ErrColor 332 'MiddleCenter'
    $script:Lg = @{ User = $u; Pw = $pw; Pw2 = $pw2; Err = $err }
    [void](New-Button -Parent $P -X 24 -Y 250 -W 332 -H 48 -Text 'Create account  →' -Style 'primary' -Font $Fnt.BtnBig -NoGate $true -Direct { Submit-Create })
    $f1 = New-Label $P 'Already have an account?' 0 318 $Fnt.Sub $Clr.Muted
    $f2 = New-Link $P 'Sign in  →' 0 318 $Clr.Orange { Build-SignIn }
    Center-Pair $f1 $f2 380
    Add-EnterKey @($u, $pw, $pw2) { Submit-Create }
    if ($prefill) { $u.Text = $prefill; $u.ReadOnly = $true }
    $script:LgForm.ActiveControl = $(if ($prefill) { $pw } else { $u })
}

function Complete-Login($acc, [bool]$remember) {
    $script:User = [string]$acc.Name
    $script:Accounts.Remember = $(if ($remember) { $script:User } else { $null })
    Save-Accounts
    $script:LoginOK = $true
    $script:LgForm.Close()
}

function Submit-SignIn {
    $L = $script:Lg
    $name = $L.User.Text.Trim(); $pw = $L.Pw.Text
    if (-not $name -or -not $pw) { $L.Err.Text = 'Enter your username and password'; return }
    $acc = $script:Accounts.Users[$name.ToLowerInvariant()]
    if (-not $acc -or -not $acc.Hash) { $L.Err.Text = 'No account with that username on this PC'; return }
    $script:LgForm.Cursor = [Windows.Forms.Cursors]::WaitCursor
    $match = ((Get-PwHash $pw $acc.Salt) -eq $acc.Hash)
    $script:LgForm.Cursor = [Windows.Forms.Cursors]::Default
    if (-not $match) { $L.Err.Text = 'Wrong password'; $L.Pw.SelectAll(); [void]$L.Pw.Focus(); return }
    Complete-Login $acc ([bool]$L.Remember.Tag.Checked)
}

function Submit-Create {
    $L = $script:Lg
    $name = $L.User.Text.Trim(); $pw = $L.Pw.Text
    if ($name -notmatch '^[A-Za-z0-9_.-]{3,20}$') { $L.Err.Text = 'Username: 3-20 letters, numbers, _ . or -'; return }
    if ($pw.Length -lt 6) { $L.Err.Text = 'Password must be at least 6 characters'; return }
    if ($pw -ne $L.Pw2.Text) { $L.Err.Text = "Passwords don't match"; return }
    $k = $name.ToLowerInvariant()
    $existing = $script:Accounts.Users[$k]
    if ($existing -and $existing.Hash) { $L.Err.Text = 'That username is already taken on this PC'; return }
    $salt = New-Salt
    $rec = @{
        Name    = $(if ($existing) { [string]$existing.Name } else { $name })
        Salt    = $salt
        Hash    = (Get-PwHash $pw $salt)
        Key     = $(if ($existing) { $existing.Key } else { $null })
        Created = (Get-Date).ToString('o')
    }
    $script:Accounts.Users[$k] = $rec
    Save-Accounts
    Complete-Login $rec $true
}

function Invoke-ForgotPassword {
    $L = $script:Lg
    $name = $L.User.Text.Trim()
    if (-not $name) { $L.Err.Text = 'Type your username first'; return }
    $acc = $script:Accounts.Users[$name.ToLowerInvariant()]
    if (-not $acc -or -not $acc.Hash) { $L.Err.Text = 'No account with that username on this PC'; return }
    $r = [Windows.Forms.MessageBox]::Show("Passwords are only stored on this PC, so they can't be recovered.`n`nSet a new password for '$($acc.Name)'? Your license key will be kept.", "SYNTAX", "YesNo", "Question")
    if ($r -ne 'Yes') { return }
    $acc.Hash = $null; $acc.Salt = $null
    Save-Accounts
    Build-CreateAccount ([string]$acc.Name)
    $script:LgTitle.Text = 'Reset password'
    $script:LgSub.Text   = "Choose a new password for $($acc.Name)"
}

function Show-Login {
    $script:LoginOK = $false
    $lf = New-Object SxForm
    $lf.Text          = 'SYNTAX - Sign in'
    $lf.ClientSize    = New-Object Drawing.Size(380, 640)
    $lf.StartPosition = 'CenterScreen'
    $lf.ForeColor     = $Clr.Text
    $lf.Font          = $Fnt.Sub
    if ($script:AppIcon) { $lf.Icon = $script:AppIcon }
    $script:LgForm = $lf
    New-TitleBar $lf 'Syntax'
    [void](New-Art $lf 'emblem' 120 52 140 108)
    $script:LgTitle = New-Label $lf 'Welcome back' 0 164 $Fnt.Welcome $Clr.Text 380 'MiddleCenter'
    $script:LgSub   = New-Label $lf 'Sign in to the Syntax console' 0 204 $Fnt.Sub $Clr.Muted 380 'MiddleCenter'
    $script:LgPanel = New-Object Windows.Forms.Panel
    $script:LgPanel.Location  = New-Object Drawing.Point(0, 244)
    $script:LgPanel.Size      = New-Object Drawing.Size(380, 396)
    $script:LgPanel.BackColor = [Drawing.Color]::Transparent
    $lf.Controls.Add($script:LgPanel)
    if ($script:Accounts.Users.Count -eq 0) { Build-CreateAccount } else { Build-SignIn }
    [void]$lf.ShowDialog()
    $lf.Dispose()
}

# ---------------------------------------------------------------- activation window
function Show-Activate {
    $dlg = New-Object SxForm
    $dlg.Text          = 'SYNTAX - License'
    $dlg.ClientSize    = New-Object Drawing.Size(440, 330)
    $dlg.StartPosition = 'CenterParent'
    $dlg.ShowInTaskbar = $false
    $dlg.ForeColor     = $Clr.Text
    $dlg.Font          = $Fnt.Sub
    New-TitleBar $dlg 'License' $false
    $lic = $script:License
    $head = if ($script:Licensed) { 'License active' } else { 'Activate SYNTAX' }
    [void](New-Label $dlg $head 22 52 $Fnt.H1 $Clr.Text)
    $msgTxt = if ($script:Licensed) {
        if ($lic.Expiry) { "Signed in as $($script:User) · valid until $($lic.Expiry.ToString('d MMM yyyy')). Paste a new key below to extend it." }
        else { "Signed in as $($script:User) · lifetime license. Thanks for supporting SYNTAX!" }
    } else { "Signed in as $($script:User). Enter the license key you were given to unlock every feature." }
    $st = New-Label $dlg $msgTxt 24 88 $Fnt.Sub $Clr.Muted 392
    $st.Height = 40
    [void](New-Label $dlg 'LICENSE KEY' 28 136 $Fnt.MonoXs $Clr.Muted)
    $tb = New-Field $dlg 24 154 392 (G 0xE8D7)
    $msg = New-Label $dlg '' 24 204 $Fnt.Sub $ErrColor 392 'MiddleCenter'
    $script:Act = @{ Box = $tb; Msg = $msg; Dlg = $dlg }
    $btxt = if ($script:Licensed) { 'Update key  →' } else { 'Activate  →' }
    [void](New-Button -Parent $dlg -X 24 -Y 230 -W 392 -H 46 -Text $btxt -Style 'primary' -Font $Fnt.BtnBig -NoGate $true -Direct { Submit-Activate })
    [void](New-Link $dlg 'Sign out' 24 293 $Clr.Muted { Invoke-SignOut })
    if ($DiscordInvite -match '^https://') { [void](New-Link $dlg 'Get a key on Discord  →' 216 293 $Clr.Orange { Start-Process $DiscordInvite } 200 'MiddleRight') }
    $tb.Add_KeyDown({ param($s, $e) if ($e.KeyCode -eq 'Return') { $e.SuppressKeyPress = $true; Submit-Activate } })
    $dlg.ActiveControl = $tb
    [void]$dlg.ShowDialog($form)
    $dlg.Dispose()
}

function Submit-Activate {
    $A = $script:Act
    $r = Test-LicenseKey $script:User $A.Box.Text
    if (-not $r.Valid) { $A.Msg.Text = $r.Error; return }
    $acc = $script:Accounts.Users[$script:User.ToLowerInvariant()]
    if ($acc) { $acc.Key = $A.Box.Text.Trim(); Save-Accounts }
    $script:License  = $r
    $script:Licensed = $true
    Update-AccountRow
    $A.Dlg.Close()
    $exp = if ($r.Expiry) { "Valid until $($r.Expiry.ToString('d MMM yyyy'))" } else { 'Lifetime license' }
    Add-Activity 'DONE' 'SYNTAX activated' $exp
    Show-Page $script:CurrentPage
}

function Invoke-SignOut {
    $script:Accounts.Remember = $null
    Save-Accounts
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`""
    if ($script:Act -and $script:Act.Dlg -and -not $script:Act.Dlg.IsDisposed) { $script:Act.Dlg.Close() }
    $form.Close()
}

function Update-AccountRow {
    $acctName.Text = $script:User
    if ($script:Licensed) {
        $acctLic.Text      = $(if ($script:License.Expiry) { 'EXPIRES ' + $script:License.Expiry.ToString('d MMM yyyy').ToUpper() } else { 'LIFETIME LICENSE' })
        $acctLic.ForeColor = $Kinds.ok.Fore
    } else {
        $acctLic.Text      = 'NO LICENSE · ACTIVATE'
        $acctLic.ForeColor = $Clr.Orange
    }
    $btnActivate.Visible = -not $script:Licensed
    if (-not $script:Busy) { Set-Idle }
}

# ---------------------------------------------------------------- auto update
function Get-NormalizedBytes([byte[]]$bytes) {
    # signatures ignore CR characters so line-ending changes on GitHub can't break them
    $enc = New-Object Text.UTF8Encoding($false)
    return , $enc.GetBytes($enc.GetString($bytes).Replace("`r", ''))
}

function Get-WebText([string]$url, [int]$timeout = 6) {
    $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec $timeout -Headers @{ 'Cache-Control' = 'no-cache' }
    $c = $r.Content
    if ($c -is [byte[]]) { $c = [Text.Encoding]::UTF8.GetString($c) }
    return ([string]$c).Trim([char]0xFEFF, ' ', "`r", "`n", "`t")
}

function Invoke-AutoUpdate([bool]$Force = $false) {
    if (-not $Force -and $script:State.AutoUpdate -eq $false) { return }
    if ($UpdateBaseUrl -notmatch '^https://') { return }
    if ($LicensePublicKey -notmatch '^[A-Za-z0-9+/=]{40,}$') { return }
    $base = $UpdateBaseUrl.TrimEnd('/') + '/'
    $splash = $null; $tmp = $null
    $oldProgress = $ProgressPreference
    $ProgressPreference = 'SilentlyContinue'
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $remote = Get-WebText ($base + 'version.txt')
        $rv = $null
        if (-not [version]::TryParse($remote, [ref]$rv)) { return }
        if ($rv -le [version]$AppVersion) { return }

        $splash = New-Object SxForm
        $splash.ClientSize    = New-Object Drawing.Size(360, 160)
        $splash.StartPosition = 'CenterScreen'
        $splash.TopMost       = $true
        $splash.Text          = 'SYNTAX - Updating'
        if ($script:AppIcon) { $splash.Icon = $script:AppIcon }
        [void](New-Art $splash 'emblem' 120 16 120 70)
        [void](New-Label $splash 'Updating SYNTAX' 0 92 $Fnt.Tile $Clr.Text 360 'MiddleCenter')
        [void](New-Label $splash "Installing v$remote..." 0 118 $Fnt.Sub $Clr.Muted 360 'MiddleCenter')
        $splash.Show()
        Pump

        $tmp = Join-Path $env:TEMP ("syntax-update-" + [guid]::NewGuid().ToString('N') + '.ps1')
        Invoke-WebRequest -Uri ($base + 'SYNTAX.ps1') -OutFile $tmp -UseBasicParsing -TimeoutSec 60
        Pump
        $sig   = [Convert]::FromBase64String((Get-WebText ($base + 'SYNTAX.ps1.sig')))
        $bytes = [IO.File]::ReadAllBytes($tmp)

        $ck = [Security.Cryptography.CngKey]::Import([Convert]::FromBase64String($LicensePublicKey), [Security.Cryptography.CngKeyBlobFormat]::EccPublicBlob)
        $ec = New-Object Security.Cryptography.ECDsaCng($ck)
        $ec.HashAlgorithm = [Security.Cryptography.CngAlgorithm]::Sha256
        $ok = $ec.VerifyData((Get-NormalizedBytes $bytes), $sig)
        $ec.Dispose(); $ck.Dispose()
        if (-not $ok) { Write-FileLog "Update v$remote rejected: signature did not match"; $script:UpdErr = "v$remote was rejected - its signature did not match"; return }

        Copy-Item -LiteralPath $PSCommandPath -Destination ($PSCommandPath + '.bak') -Force
        [IO.File]::WriteAllBytes($PSCommandPath, $bytes)
        Write-FileLog "Updated from v$AppVersion to v$remote"
        Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`""
        if ($splash) { $splash.Close(); $splash = $null }
        exit
    } catch {
        Write-FileLog "Update check failed: $($_.Exception.Message)"
        $script:UpdErr = $_.Exception.Message
    } finally {
        $ProgressPreference = $oldProgress
        if ($splash) { $splash.Close() }
        if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
    }
}

Invoke-AutoUpdate

# ---------------------------------------------------------------- sign in
$script:Accounts = Load-Accounts
$script:User     = $null
$script:Licensed = $false
$script:License  = $null
$remembered = $script:Accounts.Remember
$resume = $script:State.Resume
if ($resume) {
    $script:State.Resume = $null
    Save-State
    try {
        if (((Get-Date) - [datetime]$resume.At).TotalSeconds -lt 90 -and $script:Accounts.Users[$resume.User.ToLowerInvariant()]) { $remembered = $resume.User }
    } catch {}
}
if ($remembered -and $script:Accounts.Users[$remembered.ToLowerInvariant()] -and $script:Accounts.Users[$remembered.ToLowerInvariant()].Hash) {
    $script:User = [string]$script:Accounts.Users[$remembered.ToLowerInvariant()].Name
} else {
    Show-Login | Out-Null
    if (-not $script:LoginOK -or -not $script:User) { exit }
}
$myAcc = $script:Accounts.Users[$script:User.ToLowerInvariant()]
if ($myAcc -and $myAcc.Key) {
    $chk = Test-LicenseKey $script:User ([string]$myAcc.Key)
    if ($chk.Valid) { $script:Licensed = $true; $script:License = $chk }
}

# ---------------------------------------------------------------- window
$WinW = 1180; $WinH = 740
$form = New-Object SxForm
$form.Text          = "SYNTAX"
$form.ClientSize    = New-Object Drawing.Size($WinW, $WinH)
$form.StartPosition = "CenterScreen"
$form.ForeColor     = $Clr.Text
$form.Font          = $Fnt.Sub
if ($script:AppIcon) { $form.Icon = $script:AppIcon }
$form.Add_MouseDown({ param($s, $e) if ($e.Button -eq 'Left' -and $e.Y -lt 56) { $form.Drag() } })

# sidebar
$sidebar = New-Box $form 0 0 220 $WinH $Clr.Sidebar $null 0
[void](New-Line $form 220 0 1 $WinH)
$logoArt = New-Art $sidebar 'emblem' 10 10 56 40
$logoArt.Glowing = $false
$word = New-Label $sidebar 'SYNTAX' 66 14 $Fnt.Word $Clr.Text
$verLbl = New-Label $sidebar "v$AppVersion" 160 22 $Fnt.MonoXs $Clr.Muted
foreach ($ctl in @($sidebar, $logoArt, $word)) { $ctl.Add_MouseDown({ param($s, $e) if ($e.Button -eq 'Left' -and $e.Y -lt 56) { $form.Drag() } }) }

$actRow = New-Box $sidebar 12 62 196 40 $Clr.Panel $null 9 'Activity' $Fnt.Nav $Clr.Muted 'MiddleLeft'
$actRow.Icon = G 0xEA8F; $actRow.IconFont = $Fnt.Icon; $actRow.PadLeft = 14
$actRow.Hoverable = $true; $actRow.HoverFill = $Clr.NavHover
$actRow.Cursor = [Windows.Forms.Cursors]::Hand
$actRow.Add_Click({ if (-not $script:Busy) { Show-Page 'Activity' } })
$actBadge = New-Box $actRow 156 11 28 18 $Clr.Orange $null 9 '0' $Fnt.Badge $Clr.OnOrange
$actBadge.Visible = $false

[void](New-Line $sidebar 16 116 188 1)

function New-NavItem([int]$y, [string]$icon, [string]$text, $target) {
    $n = New-Box $sidebar 12 $y 196 40 $null $null 9 $text $Fnt.Nav $Clr.Muted 'MiddleLeft'
    $n.Icon = $icon; $n.IconFont = $Fnt.Icon; $n.PadLeft = 14
    $n.Hoverable = $true; $n.HoverFill = $Clr.NavHover; $n.AccentColor = $Clr.Orange
    $n.Cursor = [Windows.Forms.Cursors]::Hand
    $n.Tag = $target
    $n.Add_Click({ param($s, $e) if ($s.Tag -is [scriptblock]) { & $s.Tag } else { Show-Page $s.Tag } })
    [void]$script:NavItems.Add($n)
    return $n
}
[void](New-NavItem 128 (G 0xE80F) 'Home'       'Home')
[void](New-NavItem 172 (G 0xE945) 'Optimize'   'Optimize')
[void](New-NavItem 216 (G 0xE9D9) 'Stability'  'Stability')
[void](New-NavItem 260 (G 0xEDA2) 'Disk Tools' 'DiskTools')
[void](New-NavItem 304 (G 0xE790) 'Customize'  'Customize')
[void](New-NavItem 348 (G 0xE7FC) 'Game Hub'   'GameHub')
[void](New-Line $sidebar 16 402 188 1)

[void](New-NavItem ($WinH - 224) (G 0xE777) 'Restore'  'Restore')
[void](New-NavItem ($WinH - 180) (G 0xE897) 'Help'     'Help')
[void](New-NavItem ($WinH - 136) (G 0xE713) 'Settings' 'Settings')
$acct = New-Box $sidebar 12 ($WinH - 76) 196 52 $Clr.Panel $Clr.RowBorder 10
$acct.Hoverable = $true; $acct.HoverBorder = $Clr.OrangeLine
$acctIcon = New-Box $acct 10 10 32 32 $Clr.IconFill $Clr.IconBorder 8 (G 0xE77B) $Fnt.Icon $Clr.Orange
$acctName = New-Label $acct '' 50 8 $Fnt.Nav $Clr.Text 116
$acctLic  = New-Label $acct '' 51 29 $Fnt.MonoXs $Clr.Muted 130
$acctChev = New-Box $acct 168 16 20 20 $null $null 0 (G 0xE76C) $Fnt.Icon $Clr.Muted
foreach ($ctl in @($acct, $acctIcon, $acctName, $acctLic, $acctChev)) {
    $ctl.Cursor = [Windows.Forms.Cursors]::Hand
    $ctl.Add_Click({ if (-not $script:Busy) { Show-Activate } })
}

# header
$hdrTitle  = New-Label $form 'Home' 240 14 $Fnt.H1 $Clr.Text
$hdrClock  = New-Label $form (G 0xE823) 310 22 $Fnt.Icon $Clr.Muted
$hdrStatus = New-Label $form '' 330 20 $Fnt.Sub $Clr.Muted
foreach ($ctl in @($hdrTitle, $hdrStatus)) { $ctl.Add_MouseDown({ param($s, $e) if ($e.Button -eq 'Left') { $form.Drag() } }) }

$btnMin = New-Box $form ($WinW - 96) 10 40 32 $null $null 6 '' $null $Clr.Muted
$btnMin.Icon = G 0xE921; $btnMin.IconFont = $Fnt.Icon; $btnMin.Hoverable = $true; $btnMin.HoverFill = $Clr.BtnHover
$btnMin.Add_Click({ $form.WindowState = 'Minimized' })
$btnClose = New-Box $form ($WinW - 52) 10 40 32 $null $null 6 '' $null $Clr.Muted
$btnClose.Icon = G 0xE8BB; $btnClose.IconFont = $Fnt.Icon; $btnClose.Hoverable = $true; $btnClose.HoverFill = $Clr.CloseHover
$btnClose.Add_Click({ $form.Close() })

$btnActivate = New-Button -Parent $form -X ($WinW - 252) -Y 12 -W 140 -H 30 -Text 'Activate  →' -Style 'primary' -NoGate $true -Direct { Show-Activate }

# page area
$pagePanel = New-Object Windows.Forms.Panel
$pagePanel.Location  = New-Object Drawing.Point(238, 64)
$pagePanel.Size      = New-Object Drawing.Size(($WinW - 238 - 16), ($WinH - 64 - 16))
$pagePanel.BackColor = [Drawing.Color]::Transparent
$form.Controls.Add($pagePanel)

# timers
$liveTimer = New-Object Windows.Forms.Timer
$liveTimer.Interval = 1500
$liveTimer.Add_Tick({ if (-not $script:Busy) { Sample-Live; Update-Live } })

$toastTimer = New-Object Windows.Forms.Timer
$toastTimer.Interval = 4500
$toastTimer.Add_Tick({
    $toastTimer.Stop()
    if ($script:Toast -and -not $script:Toast.IsDisposed) { $script:Toast.Dispose() }
    $script:Toast = $null
})

$fanTimer = New-Object Windows.Forms.Timer
$fanTimer.Interval = 40
$fanTimer.Add_Tick({
    $fan = $script:Live['Fan']
    if ($fan -and -not $fan.IsDisposed -and $fan.Active) { $fan.Angle = ($fan.Angle + 9) % 360; $fan.Invalidate() }
})

$form.Add_Shown({
    $form.Cursor = [Windows.Forms.Cursors]::WaitCursor
    Pump
    $script:HW = Get-HardwareInfo
    $script:Pc = Get-PcProfile
    $script:OcTools = Find-OcTools
    $script:Launchers = Find-Launchers
    Sample-Live
    while ($script:CpuHist.Count -lt 40) { $script:CpuHist.Insert(0, $script:CpuNow); $script:RamHist.Insert(0, $script:MemNow) }
    Update-AccountRow
    Show-Page 'Home'
    if ($script:State.Version -and $script:State.Version -ne $AppVersion) {
        Add-Activity 'DONE' "Updated to v$AppVersion" "Auto-update installed the latest version (was v$($script:State.Version))"
    }
    $script:State.Version = $AppVersion
    Save-State
    Write-FileLog "---- SYNTAX v$AppVersion started ($script:User) ----"
    Add-Activity 'INFO' "Signed in as $($script:User)" $(if ($script:Licensed) { 'License active · all features unlocked' } else { 'No license yet · features are locked' })
    Set-Busy $true 'Scanning system'
    try { Invoke-Scan } catch {}
    Set-Busy $false
    if ($script:Scan -and $script:Scan.UpDays -ge 7) {
        Add-Activity 'WARN' "No restart in $($script:Scan.UpDays) days" 'A simple reboot often fixes slowdowns on its own'
    }
    Show-Page $script:CurrentPage
    $liveTimer.Start()
    if (-not $script:Licensed) { Show-Activate }
    $fanTimer.Start()
})
$form.Add_FormClosed({ $liveTimer.Stop(); $fanTimer.Stop(); $toastTimer.Stop(); Dump-Errors })

[void]$form.ShowDialog()
