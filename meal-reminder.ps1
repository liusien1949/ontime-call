Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

if ($false -and -not ('WindowVisualEffects' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

public static class WindowVisualEffects
{
    [StructLayout(LayoutKind.Sequential)]
    private struct AccentPolicy
    {
        public int AccentState;
        public int AccentFlags;
        public int GradientColor;
        public int AnimationId;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct WindowCompositionAttributeData
    {
        public int Attribute;
        public IntPtr Data;
        public int SizeOfData;
    }

    [DllImport("user32.dll")]
    private static extern int SetWindowCompositionAttribute(IntPtr hwnd, ref WindowCompositionAttributeData data);

    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    public static void EnableAcrylic(IntPtr handle, int gradientColor, bool darkTitleBar)
    {
        AccentPolicy accent = new AccentPolicy();
        accent.AccentState = 4;
        accent.AccentFlags = 2;
        accent.GradientColor = gradientColor;
        accent.AnimationId = 0;

        int size = Marshal.SizeOf(accent);
        IntPtr accentPtr = Marshal.AllocHGlobal(size);
        try
        {
            Marshal.StructureToPtr(accent, accentPtr, false);
            WindowCompositionAttributeData data = new WindowCompositionAttributeData();
            data.Attribute = 19;
            data.SizeOfData = size;
            data.Data = accentPtr;
            SetWindowCompositionAttribute(handle, ref data);
        }
        finally
        {
            Marshal.FreeHGlobal(accentPtr);
        }

        int dark = darkTitleBar ? 1 : 0;
        DwmSetWindowAttribute(handle, 20, ref dark, sizeof(int));
        DwmSetWindowAttribute(handle, 19, ref dark, sizeof(int));
    }
}
'@
}

if (-not ('UserIdleTracker' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

public static class UserIdleTracker
{
    [StructLayout(LayoutKind.Sequential)]
    private struct LASTINPUTINFO
    {
        public uint cbSize;
        public uint dwTime;
    }

    [DllImport("user32.dll")]
    private static extern bool GetLastInputInfo(ref LASTINPUTINFO plii);

    public static uint GetIdleMilliseconds()
    {
        LASTINPUTINFO info = new LASTINPUTINFO();
        info.cbSize = (uint)Marshal.SizeOf(typeof(LASTINPUTINFO));
        if (!GetLastInputInfo(ref info))
        {
            return 0;
        }

        return ((uint)Environment.TickCount) - info.dwTime;
    }
}
'@
}

if (-not ('AppNoFocusButton' -as [type])) {
    Add-Type -ReferencedAssemblies 'System.Windows.Forms', 'System.Drawing' -TypeDefinition @'
using System;
using System.Windows.Forms;

public class AppNoFocusButton : Button
{
    public AppNoFocusButton()
    {
        TabStop = false;
        SetStyle(ControlStyles.Selectable, false);
    }

    protected override bool ShowFocusCues
    {
        get { return false; }
    }

    protected override bool ShowKeyboardCues
    {
        get { return false; }
    }

    public override void NotifyDefault(bool value)
    {
        base.NotifyDefault(false);
    }
}
'@
}

if (-not ('MealStickyForm' -as [type])) {
    Add-Type -ReferencedAssemblies 'System.Windows.Forms', 'System.Drawing' -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;
public class MealStickyForm : Form {
    [DllImport("user32.dll")] static extern bool ReleaseCapture();
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int msg, int w, int l);
    [DllImport("user32.dll")] public static extern bool AllowSetForegroundWindow(int processId);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr handle);
    public void BeginDrag() { ReleaseCapture(); SendMessage(Handle, 0xA1, 2, 0); }
    public MealStickyForm() {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        DoubleBuffered = true;
        FormBorderStyle = FormBorderStyle.None;
    }
    protected override CreateParams CreateParams {
        get { CreateParams cp = base.CreateParams; cp.ExStyle |= 0x02000000; return cp; }
    }
    protected override void OnPaintBackground(PaintEventArgs e) {
        if (ClientRectangle.Width <= 0 || ClientRectangle.Height <= 0) return;
        using (var brush = new LinearGradientBrush(ClientRectangle, Color.FromArgb(255, 240, 180), Color.FromArgb(223, 203, 255), 35f)) {
            brush.InterpolationColors = new ColorBlend {
                Colors = new[] { Color.FromArgb(255, 236, 170), Color.FromArgb(255, 210, 221), Color.FromArgb(224, 207, 255), Color.FromArgb(195, 230, 255) },
                Positions = new[] { 0f, .35f, .7f, 1f }
            };
            e.Graphics.FillRectangle(brush, ClientRectangle);
        }
    }
    protected override void WndProc(ref Message m) {
        if (m.Msg == 0x84) {
            Point p = PointToClient(new Point(unchecked((short)((long)m.LParam & 0xffff)), unchecked((short)(((long)m.LParam >> 16) & 0xffff))));
            const int edge = 8;
            bool l = p.X < edge, r = p.X >= Width - edge, t = p.Y < edge, b = p.Y >= Height - edge;
            if (t && l) { m.Result = (IntPtr)13; return; } if (t && r) { m.Result = (IntPtr)14; return; }
            if (b && l) { m.Result = (IntPtr)16; return; } if (b && r) { m.Result = (IntPtr)17; return; }
            if (l) { m.Result = (IntPtr)10; return; } if (r) { m.Result = (IntPtr)11; return; }
            if (t) { m.Result = (IntPtr)12; return; } if (b) { m.Result = (IntPtr)15; return; }
        }
        base.WndProc(ref m);
    }
}
public class StickyCloudButton : Control {
    public bool Pinned { get; set; }
    public StickyCloudButton() { SetStyle(ControlStyles.SupportsTransparentBackColor | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint, true); BackColor = Color.Transparent; Cursor = Cursors.Hand; }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        Color ink = Pinned ? Color.FromArgb(142, 75, 139) : Color.FromArgb(161, 138, 162);
        if (Pinned) using (var halo = new SolidBrush(Color.FromArgb(100, 255, 245, 255))) e.Graphics.FillEllipse(halo, 1, 1, Width - 2, Height - 2);
        using (var pen = new Pen(ink, 2f)) {
            pen.StartCap = LineCap.Round; pen.EndCap = LineCap.Round;
            using (var path = new GraphicsPath()) {
                path.AddBezier(7, 20, 2, 20, 2, 13, 8, 13);
                path.AddBezier(8, 13, 8, 5, 19, 4, 21, 12);
                path.AddBezier(21, 12, 28, 12, 28, 20, 22, 20);
                path.AddLine(22, 20, 7, 20);
                e.Graphics.DrawPath(pen, path);
            }
        }
    }
}
public class StickyTaskViewport : Panel, IMessageFilter {
    public readonly FlowLayoutPanel Content;
    private readonly StickyScrollBar scrollBar;
    private int contentHeight;
    private int offset;
    public int ContentHeight { get { return contentHeight; } set { contentHeight = Math.Max(0, value); UpdateLayout(); } }
    public int ScrollOffset { get { return offset; } }
    public int MaxOffset { get { return Math.Max(0, contentHeight - ClientSize.Height); } }
    public bool ScrollBarShown { get { return scrollBar.Visible; } }
    public StickyTaskViewport() {
        SetStyle(ControlStyles.SupportsTransparentBackColor | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        BackColor = Color.Transparent;
        Content = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoScroll = false, BackColor = Color.Transparent, Margin = Padding.Empty };
        scrollBar = new StickyScrollBar(this);
        Controls.Add(Content);
        Controls.Add(scrollBar);
        Application.AddMessageFilter(this);
    }
    protected override void Dispose(bool disposing) {
        if (disposing) Application.RemoveMessageFilter(this);
        base.Dispose(disposing);
    }
    protected override void OnResize(EventArgs e) { base.OnResize(e); if (Content != null) UpdateLayout(); }
    public void ScrollTo(int value) { offset = Math.Max(0, Math.Min(MaxOffset, value)); Content.Top = -offset; scrollBar.Invalidate(); }
    private void UpdateLayout() {
        if (Content == null || scrollBar == null) return;
        offset = Math.Max(0, Math.Min(MaxOffset, offset));
        Content.SetBounds(0, -offset, Math.Max(1, ClientSize.Width - 14), Math.Max(ClientSize.Height, contentHeight));
        scrollBar.SetBounds(Math.Max(0, ClientSize.Width - 9), 0, 9, ClientSize.Height);
        scrollBar.Visible = MaxOffset > 0;
        scrollBar.BringToFront();
        scrollBar.Invalidate();
    }
    public bool PreFilterMessage(ref Message m) {
        if (m.Msg == 0x20A && IsHandleCreated && Visible && ClientRectangle.Contains(PointToClient(Cursor.Position))) {
            int delta = unchecked((short)(((long)m.WParam >> 16) & 0xffff));
            if (MaxOffset > 0 && delta != 0) { ScrollTo(offset - Math.Sign(delta) * 48); return true; }
        }
        return false;
    }
}
public class StickyScrollBar : Control {
    private readonly StickyTaskViewport viewport;
    private bool dragging;
    private int dragY, dragOffset;
    public StickyScrollBar(StickyTaskViewport owner) {
        viewport = owner;
        SetStyle(ControlStyles.SupportsTransparentBackColor | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint, true);
        BackColor = Color.Transparent;
        Cursor = Cursors.Hand;
    }
    private int ThumbHeight { get { return Math.Min(Height, Math.Max(24, (int)((long)Height * Height / Math.Max(1, viewport.ContentHeight)))); } }
    private int ThumbY { get { return viewport.MaxOffset == 0 ? 0 : (int)((long)(Height - ThumbHeight) * viewport.ScrollOffset / viewport.MaxOffset); } }
    protected override void OnPaint(PaintEventArgs e) {
        base.OnPaint(e);
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        if (Height <= 0 || Width <= 0) return;
        using (var track = new SolidBrush(Color.FromArgb(90, 241, 221, 242))) e.Graphics.FillRectangle(track, 3, 0, 3, Height);
        using (var thumb = new SolidBrush(Color.FromArgb(190, 163, 119, 171))) {
            int y = ThumbY, h = ThumbHeight;
            e.Graphics.FillRectangle(thumb, 2, y + 3, 5, Math.Max(1, h - 6));
            e.Graphics.FillEllipse(thumb, 2, y, 5, 6);
            e.Graphics.FillEllipse(thumb, 2, y + h - 6, 5, 6);
        }
    }
    protected override void OnMouseDown(MouseEventArgs e) {
        base.OnMouseDown(e);
        if (e.Button != MouseButtons.Left) return;
        if (e.Y < ThumbY || e.Y >= ThumbY + ThumbHeight) { viewport.ScrollTo(viewport.ScrollOffset + (e.Y < ThumbY ? -viewport.Height : viewport.Height)); return; }
        dragging = true; dragY = e.Y; dragOffset = viewport.ScrollOffset; Capture = true;
    }
    protected override void OnMouseMove(MouseEventArgs e) {
        base.OnMouseMove(e);
        if (dragging && Height > ThumbHeight) viewport.ScrollTo(dragOffset + (int)((long)(e.Y - dragY) * viewport.MaxOffset / (Height - ThumbHeight)));
    }
    protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); dragging = false; Capture = false; }
    protected override void OnMouseCaptureChanged(EventArgs e) { base.OnMouseCaptureChanged(e); if (!Capture) dragging = false; }
}
'@
}

Set-StrictMode -Version Latest
[System.Windows.Forms.Application]::EnableVisualStyles()
[System.Windows.Forms.Application]::SetCompatibleTextRenderingDefault($false)

$script:AppName = '饭点提醒'
$script:BaseDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$script:AppDataRoot = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)) 'ontime-call'
$script:ConfigDir = Join-Path $script:AppDataRoot 'config'
$script:LogDir = Join-Path $script:AppDataRoot 'logs'
$script:StateDir = Join-Path $script:AppDataRoot 'state'
$script:ConfigPath = Join-Path $script:ConfigDir 'meal-reminder.config.json'
$script:LogPath = Join-Path $script:LogDir 'meal-reminder.log'
$script:StatsPath = Join-Path $script:BaseDir 'meal-reminder.stats.log'
$script:ShowRequestPath = Join-Path $script:StateDir 'meal-reminder.show'
$script:LegacyConfigPath = Join-Path $script:BaseDir 'meal-reminder.config.json'
$script:LegacyLogPath = Join-Path $script:BaseDir 'meal-reminder.log'
$script:LegacyShowRequestPath = Join-Path $script:BaseDir 'meal-reminder.show'
$script:Config = $null
$script:MainForm = $null
$script:StickyForm = $null
$script:StickyTrayItem = $null
$script:TrayIcon = $null
$script:TrayPauseTodayItem = $null
$script:TrayNextReminderItem = $null
$script:StatusLabel = $null
$script:DetailLabel = $null
$script:ClockLabel = $null
$script:ClockDateLabel = $null
$script:MainThemeControls = $null
$script:DailyReminderRows = $null
$script:ActivePopup = $null
$script:ActivePopupForm = $null
$script:ShouldExit = $false
$script:SingleInstanceMutex = $null
$script:ThemeImages = @{}
$script:ThemeIcons = @{}
$script:LastShowRequest = ''
$script:Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$script:TrayIconBlinkTimer = $null
$script:TrayIconBlinkCount = 0
$script:TrayIconBlinkMaxCount = 6
$script:TrayIconOriginalIcon = $null
$script:TrayIconBlankIcon = $null
$script:ButtonFocusHandlers = @{}

$script:Colors = [ordered]@{
    Background = [System.Drawing.Color]::FromArgb(248, 250, 252)
    Surface     = [System.Drawing.Color]::White
    Text        = [System.Drawing.Color]::FromArgb(31, 41, 55)
    Muted       = [System.Drawing.Color]::FromArgb(107, 114, 128)
    Border      = [System.Drawing.Color]::FromArgb(226, 232, 240)
    Blue        = [System.Drawing.Color]::FromArgb(59, 130, 246)
    BlueSoft    = [System.Drawing.Color]::FromArgb(219, 234, 254)
    Green       = [System.Drawing.Color]::FromArgb(34, 197, 94)
    GreenSoft   = [System.Drawing.Color]::FromArgb(220, 252, 231)
    Orange      = [System.Drawing.Color]::FromArgb(245, 158, 11)
    OrangeSoft  = [System.Drawing.Color]::FromArgb(254, 243, 199)
    Purple      = [System.Drawing.Color]::FromArgb(139, 92, 246)
    PurpleSoft  = [System.Drawing.Color]::FromArgb(237, 233, 254)
}

function New-Color {
    param(
        [int]$R,
        [int]$G,
        [int]$B
    )
    return [System.Drawing.Color]::FromArgb($R, $G, $B)
}

function Get-ThemeMode {
    param([object]$Value)

    if ($null -eq $Value) {
        return 'Light'
    }

    switch ($Value.ToString()) {
        'Dark' { return 'Dark' }
        'Kuromi' { return 'Kuromi' }
        'Pikachu' { return 'Pikachu' }
        'LineDog' { return 'LineDog' }
        'PigHero' { return 'PigHero' }
        default { return 'Light' }
    }
}

function Get-ThemeDisplayName {
    param([object]$Value)

    switch (Get-ThemeMode -Value $Value) {
        'Dark' { return '深色模式' }
        'Kuromi' { return '库洛米主题' }
        'Pikachu' { return '皮卡丘主题' }
        'LineDog' { return '线条小狗主题' }
        'PigHero' { return '猪猪侠主题' }
        default { return '浅色模式' }
    }
}

function Get-ThemeElementText {
    param([object]$Value)

    switch (Get-ThemeMode -Value $Value) {
        'Kuromi' { return '库洛米' }
        'Pikachu' { return '皮卡丘 | 闪电能量' }
        'LineDog' { return '线条小狗 | 双狗饭点' }
        'PigHero' { return '猪猪侠 | 红甲勇气' }
        'Dark' { return '深色 | 夜间低亮' }
        default { return '浅色 | 清爽工作台' }
    }
}

function Get-ThemeWindowTitle {
    param(
        [object]$Theme,
        [string]$Suffix = ''
    )

    $baseTitle = switch (Get-ThemeMode -Value $Theme) {
        'Kuromi' { '库洛米饭点提醒' }
        'Pikachu' { '皮卡丘饭点提醒' }
        'LineDog' { '线条小狗饭点提醒' }
        'PigHero' { '猪猪侠饭点提醒' }
        default { $script:AppName }
    }

    if ([string]::IsNullOrWhiteSpace($Suffix)) {
        return $baseTitle
    }

    return ('{0} - {1}' -f $baseTitle, $Suffix)
}

function Get-ThemeIndex {
    param([object]$Value)

    switch (Get-ThemeMode -Value $Value) {
        'Dark' { return 1 }
        'Kuromi' { return 2 }
        'Pikachu' { return 3 }
        'LineDog' { return 4 }
        'PigHero' { return 5 }
        default { return 0 }
    }
}

function Get-ThemeFromIndex {
    param([int]$Index)

    switch ($Index) {
        1 { return 'Dark' }
        2 { return 'Kuromi' }
        3 { return 'Pikachu' }
        4 { return 'LineDog' }
        5 { return 'PigHero' }
        default { return 'Light' }
    }
}

function Get-BuiltInIconDefinitions {
    return @(
        [pscustomobject]@{ Key = 'meal-clock'; Display = '饭点闹钟'; File = 'meal-clock.ico' },
        [pscustomobject]@{ Key = 'kuromi-clock'; Display = '库洛米闹钟'; File = 'kuromi-clock.ico' },
        [pscustomobject]@{ Key = 'pikachu-clock'; Display = '皮卡丘闹钟'; File = 'pikachu-clock.ico' },
        [pscustomobject]@{ Key = 'tdog-clock'; Display = '线条小狗闹钟'; File = 'tdog-clock.ico' },
        [pscustomobject]@{ Key = 'work-badge'; Display = '工牌打卡'; File = 'work-badge.ico' },
        [pscustomobject]@{ Key = 'night-bowl'; Display = '月亮饭碗'; File = 'night-bowl.ico' }
    )
}

function Get-BuiltInIconDefinition {
    param([string]$Key)

    foreach ($item in (Get-BuiltInIconDefinitions)) {
        if ($item.Key -eq $Key) {
            return $item
        }
    }

    return $null
}

function Get-BuiltInIconPath {
    param([string]$Key)

    $item = Get-BuiltInIconDefinition -Key $Key
    if ($null -eq $item) {
        return $null
    }

    $path = Join-Path $script:BaseDir ('assets\icons\{0}' -f $item.File)
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        return $path
    }

    return $null
}

function Get-AppIconPreference {
    if ($null -eq $script:Config -or $null -eq $script:Config.Preferences -or -not ($script:Config.Preferences.PSObject.Properties.Name -contains 'Icon') -or $null -eq $script:Config.Preferences.Icon) {
        return [pscustomobject]@{
            Mode = 'FollowTheme'
            BuiltIn = ''
            CustomPath = ''
        }
    }

    $icon = $script:Config.Preferences.Icon
    $mode = if ($icon.PSObject.Properties.Name -contains 'Mode') { [string]$icon.Mode } else { 'FollowTheme' }
    if ($mode -notin @('FollowTheme', 'BuiltIn', 'Custom')) {
        $mode = 'FollowTheme'
    }

    return [pscustomobject]@{
        Mode = $mode
        BuiltIn = if ($icon.PSObject.Properties.Name -contains 'BuiltIn') { [string]$icon.BuiltIn } else { '' }
        CustomPath = if ($icon.PSObject.Properties.Name -contains 'CustomPath') { [string]$icon.CustomPath } else { '' }
    }
}

function Set-AppIconPreference {
    param(
        [string]$Mode,
        [string]$BuiltIn = '',
        [string]$CustomPath = ''
    )

    if ($Mode -notin @('FollowTheme', 'BuiltIn', 'Custom')) {
        $Mode = 'FollowTheme'
    }

    if (-not ($script:Config.Preferences.PSObject.Properties.Name -contains 'Icon') -or $null -eq $script:Config.Preferences.Icon) {
        $script:Config.Preferences | Add-Member -MemberType NoteProperty -Name Icon -Value ([pscustomobject]@{
            Mode = $Mode
            BuiltIn = $BuiltIn
            CustomPath = $CustomPath
        }) -Force
    }
    else {
        $script:Config.Preferences.Icon | Add-Member -MemberType NoteProperty -Name Mode -Value $Mode -Force
        $script:Config.Preferences.Icon | Add-Member -MemberType NoteProperty -Name BuiltIn -Value $BuiltIn -Force
        $script:Config.Preferences.Icon | Add-Member -MemberType NoteProperty -Name CustomPath -Value $CustomPath -Force
    }
}

function Get-ThemeAssetPath {
    param(
        [object]$Theme,
        [ValidateSet('badge', 'popup', 'banner')] [string]$Kind
    )

    $themeMode = Get-ThemeMode -Value $Theme
    $prefix = switch ($themeMode) {
        'Kuromi' { 'kuromi' }
        'Pikachu' { 'pikachu' }
        'LineDog' { 'tdog' }
        'PigHero' { 'pighero' }
        default { $null }
    }

    if ([string]::IsNullOrWhiteSpace($prefix)) {
        return $null
    }

    if ($Kind -eq 'banner' -and $themeMode -eq 'Pikachu') {
        return $null
    }

    $path = Join-Path $script:BaseDir ('assets\themes\{0}-{1}.png' -f $prefix, $Kind)
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        return $path
    }

    return $null
}

function Get-ThemeCachePath {
    param(
        [object]$Theme,
        [ValidateSet('badge', 'popup', 'banner')] [string]$Kind
    )

    $themeMode = Get-ThemeMode -Value $Theme
    $prefix = switch ($themeMode) {
        'Kuromi' { 'kuromi' }
        'Pikachu' { 'pikachu' }
        'LineDog' { 'tdog' }
        'PigHero' { 'pighero' }
        default { $null }
    }

    if ([string]::IsNullOrWhiteSpace($prefix)) {
        return $null
    }

    $cacheDir = Join-Path $script:AppDataRoot 'cache\themes'
    return (Join-Path $cacheDir ('{0}-{1}.cache.png' -f $prefix, $Kind))
}

function Get-ThemeImage {
    param(
        [object]$Theme,
        [ValidateSet('badge', 'popup', 'banner')] [string]$Kind
    )

    $path = Get-ThemeAssetPath -Theme $Theme -Kind $Kind
    if ([string]::IsNullOrWhiteSpace($path)) {
        return $null
    }

    $key = '{0}|{1}' -f (Get-ThemeMode -Value $Theme), $Kind
    if ($script:ThemeImages.ContainsKey($key)) {
        return $script:ThemeImages[$key]
    }

    try {
        $cachePath = Get-ThemeCachePath -Theme $Theme -Kind $Kind
        if (-not [string]::IsNullOrWhiteSpace($cachePath) -and (Test-Path -LiteralPath $cachePath -PathType Leaf)) {
            $sourceInfo = Get-Item -LiteralPath $path
            $cacheInfo = Get-Item -LiteralPath $cachePath
            if ($cacheInfo.LastWriteTimeUtc -ge $sourceInfo.LastWriteTimeUtc) {
                $stream = [System.IO.File]::Open($cachePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                try {
                    $cached = [System.Drawing.Image]::FromStream($stream)
                    $copy = New-Object System.Drawing.Bitmap($cached)
                    $cached.Dispose()
                    $script:ThemeImages[$key] = $copy
                    return $copy
                }
                finally {
                    $stream.Dispose()
                }
            }
        }

        $stream = [System.IO.File]::Open($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $loaded = [System.Drawing.Image]::FromStream($stream)
            $copy = if ($Kind -eq 'badge' -or $Kind -eq 'popup') {
                New-ThemeCleanImage -Source $loaded -TargetWidth 256 -TargetHeight 256 -RemoveDarkEdges $false
            }
            elseif ($Kind -eq 'banner') {
                New-ThemeCleanImage -Source $loaded -TargetWidth 1320 -TargetHeight 148 -RemoveDarkEdges $false
            }
            else {
                New-Object System.Drawing.Bitmap($loaded)
            }
            $loaded.Dispose()
            if (-not [string]::IsNullOrWhiteSpace($cachePath)) {
                $cacheDir = Split-Path -Parent $cachePath
                if (-not (Test-Path -LiteralPath $cacheDir -PathType Container)) {
                    New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null
                }
                try {
                    $copy.Save($cachePath, [System.Drawing.Imaging.ImageFormat]::Png)
                }
                catch {
                    Write-AppLog -Event 'ThemeImageCacheSaveFailed' -Message ('{0}：{1}' -f $cachePath, $_.Exception.Message) -Level 'WARN'
                }
            }
            $script:ThemeImages[$key] = $copy
            return $copy
        }
        finally {
            $stream.Dispose()
        }
    }
    catch {
        Write-AppLog -Event 'ThemeImageLoadFailed' -Message ('{0}：{1}' -f $path, $_.Exception.Message) -Level 'WARN'
        return $null
    }
}

function Test-EdgeBackgroundColor {
    param(
        [System.Drawing.Color]$Color,
        [bool]$RemoveDarkEdges = $false
    )

    if ($Color.A -lt 12) {
        return $true
    }

    $max = [Math]::Max($Color.R, [Math]::Max($Color.G, $Color.B))
    $min = [Math]::Min($Color.R, [Math]::Min($Color.G, $Color.B))
    $range = $max - $min
    if ($Color.R -ge 218 -and $Color.G -ge 218 -and $Color.B -ge 218 -and $range -le 42) {
        return $true
    }

    if ($range -le 34 -and $max -ge 120) {
        return $true
    }

    if ($RemoveDarkEdges -and $range -le 34 -and $max -le 72) {
        return $true
    }

    return $false
}

function New-ThemeScaledImage {
    param(
        [System.Drawing.Image]$Source,
        [int]$TargetWidth,
        [int]$TargetHeight
    )

    if ($null -eq $Source) {
        return $null
    }

    $scale = [Math]::Min(($TargetWidth / $Source.Width), ($TargetHeight / $Source.Height))
    $drawWidth = [Math]::Max(1, [int]($Source.Width * $scale))
    $drawHeight = [Math]::Max(1, [int]($Source.Height * $scale))
    $x = [int](($TargetWidth - $drawWidth) / 2)
    $y = [int](($TargetHeight - $drawHeight) / 2)

    $bmp = New-Object System.Drawing.Bitmap($TargetWidth, $TargetHeight, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $graphics.Clear([System.Drawing.Color]::Transparent)
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.DrawImage($Source, $x, $y, $drawWidth, $drawHeight)
    }
    finally {
        $graphics.Dispose()
    }

    return $bmp
}

function New-ThemeCleanImage {
    param(
        [System.Drawing.Image]$Source,
        [int]$TargetWidth,
        [int]$TargetHeight,
        [bool]$RemoveDarkEdges = $false
    )

    if ($null -eq $Source) {
        return $null
    }

    $scale = [Math]::Min(($TargetWidth / $Source.Width), ($TargetHeight / $Source.Height))
    $drawWidth = [Math]::Max(1, [int]($Source.Width * $scale))
    $drawHeight = [Math]::Max(1, [int]($Source.Height * $scale))
    $x = [int](($TargetWidth - $drawWidth) / 2)
    $y = [int](($TargetHeight - $drawHeight) / 2)

    $bmp = New-Object System.Drawing.Bitmap($TargetWidth, $TargetHeight, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $graphics.Clear([System.Drawing.Color]::Transparent)
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.DrawImage($Source, $x, $y, $drawWidth, $drawHeight)
    }
    finally {
        $graphics.Dispose()
    }

    $width = $bmp.Width
    $height = $bmp.Height
    $visited = New-Object 'bool[]' ($width * $height)
    $queue = New-Object 'System.Collections.Generic.Queue[int]'

    $enqueuePixel = {
        param([int]$px, [int]$py)
        if ($px -lt 0 -or $py -lt 0 -or $px -ge $width -or $py -ge $height) {
            return
        }

        $index = ($py * $width) + $px
        if ($visited[$index]) {
            return
        }

        $visited[$index] = $true
        if (Test-EdgeBackgroundColor -Color $bmp.GetPixel($px, $py) -RemoveDarkEdges $RemoveDarkEdges) {
            $queue.Enqueue($index)
        }
    }

    for ($i = 0; $i -lt $width; $i++) {
        & $enqueuePixel $i 0
        & $enqueuePixel $i ($height - 1)
    }
    for ($i = 0; $i -lt $height; $i++) {
        & $enqueuePixel 0 $i
        & $enqueuePixel ($width - 1) $i
    }

    while ($queue.Count -gt 0) {
        $index = $queue.Dequeue()
        $px = $index % $width
        $py = [int][Math]::Floor($index / $width)
        $bmp.SetPixel($px, $py, [System.Drawing.Color]::Transparent)
        & $enqueuePixel ($px - 1) $py
        & $enqueuePixel ($px + 1) $py
        & $enqueuePixel $px ($py - 1)
        & $enqueuePixel $px ($py + 1)
    }

    return $bmp
}

function Set-ThemedPicture {
    param(
        [System.Windows.Forms.PictureBox]$PictureBox,
        [ValidateSet('badge', 'popup', 'banner')] [string]$Kind
    )

    if ($null -eq $PictureBox) {
        return
    }

    $image = Get-ThemeImage -Theme $script:Config.Preferences.Theme -Kind $Kind
    if ($null -eq $image) {
        $PictureBox.Image = $null
        $PictureBox.Visible = $false
        return
    }

    $PictureBox.Image = $image
    if ($Kind -eq 'banner') {
        $PictureBox.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::StretchImage
    }
    else {
        $PictureBox.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
    }
    $PictureBox.Visible = $true
}

function Get-ThemeImageBackColor {
    param([object]$Theme)

    switch (Get-ThemeMode -Value $Theme) {
        'Kuromi' { return [System.Drawing.Color]::FromArgb(252, 246, 255) }
        'Pikachu' { return [System.Drawing.Color]::FromArgb(255, 252, 224) }
        'LineDog' { return [System.Drawing.Color]::FromArgb(255, 251, 239) }
        default { return $script:Colors.Background }
    }
}

function New-IconFromImage {
    param(
        [System.Drawing.Image]$Image,
        [string]$CacheKey
    )

    if ($null -eq $Image) {
        return [System.Drawing.SystemIcons]::Information
    }
    if (-not [string]::IsNullOrWhiteSpace($CacheKey) -and $script:ThemeIcons.ContainsKey($CacheKey)) {
        return $script:ThemeIcons[$CacheKey]
    }

    $bmp = New-Object System.Drawing.Bitmap(32, 32, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $graphics.Clear([System.Drawing.Color]::Transparent)
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.DrawImage($Image, 0, 0, 32, 32)
    }
    finally {
        $graphics.Dispose()
    }

    try {
        $icon = [System.Drawing.Icon]::FromHandle($bmp.GetHicon()).Clone()
        if (-not [string]::IsNullOrWhiteSpace($CacheKey)) {
            $script:ThemeIcons[$CacheKey] = $icon
        }
        return $icon
    }
    catch {
        Write-AppLog -Event 'AppIconCreateFailed' -Message $_.Exception.Message -Level 'WARN'
        return [System.Drawing.SystemIcons]::Information
    }
    finally {
        $bmp.Dispose()
    }
}

function Get-IconFromFile {
    param(
        [string]$Path,
        [string]$CacheKey
    )

    if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return [System.Drawing.SystemIcons]::Information
    }
    if (-not [string]::IsNullOrWhiteSpace($CacheKey) -and $script:ThemeIcons.ContainsKey($CacheKey)) {
        return $script:ThemeIcons[$CacheKey]
    }

    $ext = [System.IO.Path]::GetExtension($Path).ToLowerInvariant()
    try {
        if ($ext -eq '.ico') {
            $icon = (New-Object System.Drawing.Icon($Path)).Clone()
            if (-not [string]::IsNullOrWhiteSpace($CacheKey)) {
                $script:ThemeIcons[$CacheKey] = $icon
            }
            return $icon
        }

        $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $loaded = [System.Drawing.Image]::FromStream($stream)
            try {
                return (New-IconFromImage -Image $loaded -CacheKey $CacheKey)
            }
            finally {
                $loaded.Dispose()
            }
        }
        finally {
            $stream.Dispose()
        }
    }
    catch {
        Write-AppLog -Event 'AppIconLoadFailed' -Message ('{0}：{1}' -f $Path, $_.Exception.Message) -Level 'WARN'
        return [System.Drawing.SystemIcons]::Information
    }
}

function New-BitmapFromIcon {
    param(
        [System.Drawing.Icon]$Icon,
        [int]$Size = 42
    )

    if ($null -eq $Icon) {
        return $null
    }

    $bitmap = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.Clear([System.Drawing.Color]::Transparent)
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.DrawIcon($Icon, (New-Object System.Drawing.Rectangle(0, 0, $Size, $Size)))
    }
    finally {
        $graphics.Dispose()
    }

    return $bitmap
}

function Get-ThemeIcon {
    param([object]$Theme)

    $themeMode = Get-ThemeMode -Value $Theme
    if ($themeMode -eq 'Light') {
        $path = Get-BuiltInIconPath -Key 'work-badge'
        if ($path) {
            return (Get-IconFromFile -Path $path -CacheKey 'theme:Light')
        }
        return [System.Drawing.SystemIcons]::Information
    }
    if ($themeMode -eq 'Dark') {
        $path = Get-BuiltInIconPath -Key 'meal-clock'
        if ($path) {
            return (Get-IconFromFile -Path $path -CacheKey 'theme:Dark')
        }
        return [System.Drawing.SystemIcons]::Information
    }

    $image = Get-ThemeImage -Theme $themeMode -Kind 'badge'
    return (New-IconFromImage -Image $image -CacheKey ('theme:{0}' -f $themeMode))
}

function Get-AppIcon {
    $preference = Get-AppIconPreference
    if ($preference.Mode -eq 'BuiltIn') {
        $path = Get-BuiltInIconPath -Key $preference.BuiltIn
        if ($path) {
            return (Get-IconFromFile -Path $path -CacheKey ('builtin:{0}' -f $preference.BuiltIn))
        }
    }
    elseif ($preference.Mode -eq 'Custom') {
        if (Test-Path -LiteralPath $preference.CustomPath -PathType Leaf) {
            return (Get-IconFromFile -Path $preference.CustomPath -CacheKey ('custom:{0}' -f $preference.CustomPath))
        }
    }

    return (Get-ThemeIcon -Theme $script:Config.Preferences.Theme)
}

function Set-FormThemeIdentity {
    param(
        [System.Windows.Forms.Form]$Form,
        [string]$Suffix = ''
    )

    if ($null -eq $Form -or $Form.IsDisposed) {
        return
    }

    $Form.Text = Get-ThemeWindowTitle -Theme $script:Config.Preferences.Theme -Suffix $Suffix
    try {
        $Form.Icon = Get-AppIcon
    }
    catch {
    }
}

function Set-ThemeColors {
    param([object]$Theme)

    $themeMode = Get-ThemeMode -Value $Theme
    if ($themeMode -eq 'Dark') {
        $script:Colors.Background = [System.Drawing.Color]::FromArgb(18, 18, 21)
        $script:Colors.Surface = [System.Drawing.Color]::FromArgb(31, 32, 36)
        $script:Colors.Text = [System.Drawing.Color]::FromArgb(236, 238, 242)
        $script:Colors.Muted = [System.Drawing.Color]::FromArgb(166, 168, 176)
        $script:Colors.Border = [System.Drawing.Color]::FromArgb(72, 75, 84)
        $script:Colors.Blue = [System.Drawing.Color]::FromArgb(96, 165, 250)
        $script:Colors.BlueSoft = [System.Drawing.Color]::FromArgb(24, 52, 80)
        $script:Colors.Green = [System.Drawing.Color]::FromArgb(74, 222, 128)
        $script:Colors.GreenSoft = [System.Drawing.Color]::FromArgb(24, 70, 48)
        $script:Colors.Orange = [System.Drawing.Color]::FromArgb(251, 191, 36)
        $script:Colors.OrangeSoft = [System.Drawing.Color]::FromArgb(92, 57, 20)
        $script:Colors.Purple = [System.Drawing.Color]::FromArgb(167, 139, 250)
        $script:Colors.PurpleSoft = [System.Drawing.Color]::FromArgb(58, 38, 92)
        return
    }

    if ($themeMode -eq 'Kuromi') {
        $script:Colors.Background = [System.Drawing.Color]::FromArgb(32, 24, 38)
        $script:Colors.Surface = [System.Drawing.Color]::FromArgb(48, 36, 57)
        $script:Colors.Text = [System.Drawing.Color]::FromArgb(248, 239, 255)
        $script:Colors.Muted = [System.Drawing.Color]::FromArgb(211, 188, 222)
        $script:Colors.Border = [System.Drawing.Color]::FromArgb(108, 77, 130)
        $script:Colors.Blue = [System.Drawing.Color]::FromArgb(233, 92, 178)
        $script:Colors.BlueSoft = [System.Drawing.Color]::FromArgb(91, 45, 78)
        $script:Colors.Green = [System.Drawing.Color]::FromArgb(178, 131, 255)
        $script:Colors.GreenSoft = [System.Drawing.Color]::FromArgb(69, 48, 104)
        $script:Colors.Orange = [System.Drawing.Color]::FromArgb(255, 171, 213)
        $script:Colors.OrangeSoft = [System.Drawing.Color]::FromArgb(91, 50, 75)
        $script:Colors.Purple = [System.Drawing.Color]::FromArgb(193, 116, 255)
        $script:Colors.PurpleSoft = [System.Drawing.Color]::FromArgb(68, 45, 88)
        return
    }

    if ($themeMode -eq 'Pikachu') {
        $script:Colors.Background = [System.Drawing.Color]::FromArgb(255, 249, 210)
        $script:Colors.Surface = [System.Drawing.Color]::FromArgb(255, 253, 235)
        $script:Colors.Text = [System.Drawing.Color]::FromArgb(69, 49, 20)
        $script:Colors.Muted = [System.Drawing.Color]::FromArgb(123, 95, 37)
        $script:Colors.Border = [System.Drawing.Color]::FromArgb(237, 199, 82)
        $script:Colors.Blue = [System.Drawing.Color]::FromArgb(218, 52, 53)
        $script:Colors.BlueSoft = [System.Drawing.Color]::FromArgb(255, 229, 216)
        $script:Colors.Green = [System.Drawing.Color]::FromArgb(55, 118, 190)
        $script:Colors.GreenSoft = [System.Drawing.Color]::FromArgb(222, 238, 255)
        $script:Colors.Orange = [System.Drawing.Color]::FromArgb(230, 170, 0)
        $script:Colors.OrangeSoft = [System.Drawing.Color]::FromArgb(255, 239, 148)
        $script:Colors.Purple = [System.Drawing.Color]::FromArgb(86, 65, 39)
        $script:Colors.PurpleSoft = [System.Drawing.Color]::FromArgb(244, 227, 170)
        return
    }

    if ($themeMode -eq 'LineDog') {
        $script:Colors.Background = [System.Drawing.Color]::FromArgb(255, 248, 232)
        $script:Colors.Surface = [System.Drawing.Color]::FromArgb(255, 253, 246)
        $script:Colors.Text = [System.Drawing.Color]::FromArgb(72, 48, 31)
        $script:Colors.Muted = [System.Drawing.Color]::FromArgb(136, 108, 78)
        $script:Colors.Border = [System.Drawing.Color]::FromArgb(236, 211, 173)
        $script:Colors.Blue = [System.Drawing.Color]::FromArgb(65, 141, 198)
        $script:Colors.BlueSoft = [System.Drawing.Color]::FromArgb(225, 242, 255)
        $script:Colors.Green = [System.Drawing.Color]::FromArgb(83, 166, 124)
        $script:Colors.GreenSoft = [System.Drawing.Color]::FromArgb(229, 248, 235)
        $script:Colors.Orange = [System.Drawing.Color]::FromArgb(230, 157, 63)
        $script:Colors.OrangeSoft = [System.Drawing.Color]::FromArgb(255, 239, 207)
        $script:Colors.Purple = [System.Drawing.Color]::FromArgb(205, 119, 91)
        $script:Colors.PurpleSoft = [System.Drawing.Color]::FromArgb(255, 231, 219)
        return
    }

    if ($themeMode -eq 'PigHero') {
        $script:Colors.Background = [System.Drawing.Color]::FromArgb(255, 239, 236)
        $script:Colors.Surface = [System.Drawing.Color]::FromArgb(255, 250, 247)
        $script:Colors.Text = [System.Drawing.Color]::FromArgb(82, 35, 38)
        $script:Colors.Muted = [System.Drawing.Color]::FromArgb(142, 81, 78)
        $script:Colors.Border = [System.Drawing.Color]::FromArgb(240, 181, 173)
        $script:Colors.Blue = [System.Drawing.Color]::FromArgb(214, 49, 60)
        $script:Colors.BlueSoft = [System.Drawing.Color]::FromArgb(255, 222, 221)
        $script:Colors.Green = [System.Drawing.Color]::FromArgb(255, 154, 47)
        $script:Colors.GreenSoft = [System.Drawing.Color]::FromArgb(255, 232, 198)
        $script:Colors.Orange = [System.Drawing.Color]::FromArgb(239, 91, 67)
        $script:Colors.OrangeSoft = [System.Drawing.Color]::FromArgb(255, 224, 213)
        $script:Colors.Purple = [System.Drawing.Color]::FromArgb(197, 53, 86)
        $script:Colors.PurpleSoft = [System.Drawing.Color]::FromArgb(255, 221, 232)
        return
    }

    $script:Colors.Background = [System.Drawing.Color]::FromArgb(243, 246, 250)
    $script:Colors.Surface = [System.Drawing.Color]::White
    $script:Colors.Text = [System.Drawing.Color]::FromArgb(31, 41, 55)
    $script:Colors.Muted = [System.Drawing.Color]::FromArgb(107, 114, 128)
    $script:Colors.Border = [System.Drawing.Color]::FromArgb(216, 224, 235)
    $script:Colors.Blue = [System.Drawing.Color]::FromArgb(42, 101, 189)
    $script:Colors.BlueSoft = [System.Drawing.Color]::FromArgb(231, 239, 252)
    $script:Colors.Green = [System.Drawing.Color]::FromArgb(22, 150, 92)
    $script:Colors.GreenSoft = [System.Drawing.Color]::FromArgb(227, 246, 236)
    $script:Colors.Orange = [System.Drawing.Color]::FromArgb(190, 112, 24)
    $script:Colors.OrangeSoft = [System.Drawing.Color]::FromArgb(250, 237, 218)
    $script:Colors.Purple = [System.Drawing.Color]::FromArgb(106, 76, 172)
    $script:Colors.PurpleSoft = [System.Drawing.Color]::FromArgb(238, 233, 248)
}

function New-AlphaColor {
    param(
        [int]$Alpha,
        [System.Drawing.Color]$Color
    )

    return [System.Drawing.Color]::FromArgb($Alpha, $Color.R, $Color.G, $Color.B)
}

function Blend-Color {
    param(
        [System.Drawing.Color]$From,
        [System.Drawing.Color]$To,
        [double]$Amount
    )

    $amountValue = [Math]::Max(0, [Math]::Min(1, $Amount))
    $r = [int]($From.R + (($To.R - $From.R) * $amountValue))
    $g = [int]($From.G + (($To.G - $From.G) * $amountValue))
    $b = [int]($From.B + (($To.B - $From.B) * $amountValue))
    return [System.Drawing.Color]::FromArgb($r, $g, $b)
}

function New-RoundedRectanglePath {
    param(
        [System.Drawing.Rectangle]$Bounds,
        [int]$Radius
    )

    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $diameter = [Math]::Max(2, $Radius * 2)
    $path.AddArc($Bounds.X, $Bounds.Y, $diameter, $diameter, 180, 90)
    $path.AddArc($Bounds.Right - $diameter, $Bounds.Y, $diameter, $diameter, 270, 90)
    $path.AddArc($Bounds.Right - $diameter, $Bounds.Bottom - $diameter, $diameter, $diameter, 0, 90)
    $path.AddArc($Bounds.X, $Bounds.Bottom - $diameter, $diameter, $diameter, 90, 90)
    $path.CloseFigure()
    return $path
}

function Get-AcrylicGradientColor {
    param([object]$Theme)

    $themeMode = Get-ThemeMode -Value $Theme
    $base = if ($themeMode -eq 'Dark') {
        [System.Drawing.Color]::FromArgb(18, 18, 21)
    }
    else {
        [System.Drawing.Color]::FromArgb(248, 250, 252)
    }

    $alpha = if ($themeMode -eq 'Dark') { 188 } else { 170 }
    return (($alpha -shl 24) -bor ($base.B -shl 16) -bor ($base.G -shl 8) -bor $base.R)
}

function Enable-WindowGlass {
    param([System.Windows.Forms.Form]$Form)

    Apply-AppButtonChrome -Root $Form
}

function Disable-ButtonFocusFrame {
    param([System.Windows.Forms.Button]$Button)

    if ($null -eq $Button -or $Button.IsDisposed) {
        return
    }

    $Button.TabStop = $false

    $key = [System.Runtime.CompilerServices.RuntimeHelpers]::GetHashCode($Button)
    if ($script:ButtonFocusHandlers.ContainsKey($key)) {
        return
    }

    $clearFocus = {
        param($sender, $e)

        if ($null -eq $sender -or $sender.IsDisposed -or $null -eq $sender.Parent -or $sender.Parent.IsDisposed) {
            return
        }

        try {
            [void]$sender.Parent.Focus()
        }
        catch {
        }
    }

    $Button.Add_MouseUp($clearFocus)
    $Button.Add_GotFocus($clearFocus)
    $script:ButtonFocusHandlers[$key] = $true
}

function Apply-AppButtonChrome {
    param([System.Windows.Forms.Control]$Root)

    if ($null -eq $Root -or $Root.IsDisposed) {
        return
    }

    foreach ($control in @($Root.Controls)) {
        if ($control -is [System.Windows.Forms.Button]) {
            $control.UseVisualStyleBackColor = $false
            $control.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
            $control.Cursor = [System.Windows.Forms.Cursors]::Hand
            $control.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Regular)
            $control.Padding = New-Object System.Windows.Forms.Padding(0)
            Disable-ButtonFocusFrame -Button $control
            if ($control.FlatAppearance.BorderSize -le 0) {
                $control.FlatAppearance.BorderSize = 1
            }
            if ($control.FlatAppearance.BorderColor.ToArgb() -eq [System.Drawing.Color]::Empty.ToArgb()) {
                $control.FlatAppearance.BorderColor = $script:Colors.Border
            }
            $control.FlatAppearance.MouseOverBackColor = Blend-Color -From $control.BackColor -To $script:Colors.Border -Amount 0.38
            $control.FlatAppearance.MouseDownBackColor = Blend-Color -From $control.BackColor -To $script:Colors.Border -Amount 0.62
        }

        if ($control.Controls.Count -gt 0) {
            Apply-AppButtonChrome -Root $control
        }
    }
}

function Set-FormBackdrop {
    param([System.Windows.Forms.Form]$Form)

    if ($null -eq $Form) {
        return
    }

    $Form.BackColor = $script:Colors.Background
}

function Set-GlassPanel {
    param(
        [System.Windows.Forms.Control]$Control,
        [int]$Radius = 18
    )

    if ($null -eq $Control) {
        return
    }

    $Control.BackColor = $script:Colors.Surface
    $Control.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
}

function Update-GlassPanel {
    param(
        [System.Windows.Forms.Control]$Control,
        [int]$Radius = 18,
        [int]$FillAlpha = 168
    )

    if ($null -eq $Control) {
        return
    }

    $Control.BackColor = $script:Colors.Surface
    $Control.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $Control.Invalidate()
}

function Start-FormFadeIn {
    param(
        [System.Windows.Forms.Form]$Form,
        [double]$TargetOpacity = 0.98
    )

    if ($null -eq $Form -or $Form.IsDisposed) {
        return
    }

    $Form.Opacity = 0.0
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 15
    $timer.Tag = [pscustomobject]@{
        Form = $Form
        Target = $TargetOpacity
        Step = 0
        Total = 12
    }
    $timer.Add_Tick({
        param($sender, $e)
        $state = $sender.Tag
        if ($state.Form.IsDisposed) {
            $sender.Stop()
            $sender.Dispose()
            return
        }

        $state.Step++
        $progress = [Math]::Min(1, $state.Step / $state.Total)
        $eased = 1 - [Math]::Pow((1 - $progress), 3)
        $state.Form.Opacity = $state.Target * $eased

        if ($progress -ge 1) {
            $state.Form.Opacity = $state.Target
            $sender.Stop()
            $sender.Dispose()
        }
    })
    $timer.Start()
}

function Start-ButtonColorAnimation {
    param(
        [System.Windows.Forms.Button]$Button,
        [System.Drawing.Color]$BackColor,
        [System.Drawing.Color]$ForeColor
    )

    if ($null -eq $Button -or $null -eq $Button.Tag) {
        return
    }

    $state = $Button.Tag
    if ($state.AnimationTimer) {
        $state.AnimationTimer.Stop()
        $state.AnimationTimer.Dispose()
    }

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 14
    $timer.Tag = $Button
    $state.AnimationTimer = $timer
    $state.Step = 0
    $state.TotalSteps = 9
    $state.StartBack = $Button.BackColor
    $state.StartFore = $Button.ForeColor
    $state.TargetBack = $BackColor
    $state.TargetFore = $ForeColor

    $timer.Add_Tick({
        param($sender, $e)

        $button = [System.Windows.Forms.Button]$sender.Tag
        if ($null -eq $button -or $button.IsDisposed -or $null -eq $button.Tag) {
            $sender.Stop()
            $sender.Dispose()
            return
        }

        $state = $button.Tag
        $state.Step++
        $progress = [Math]::Min(1, $state.Step / $state.TotalSteps)
        $eased = 1 - [Math]::Pow((1 - $progress), 2)
        $button.BackColor = Blend-Color -From $state.StartBack -To $state.TargetBack -Amount $eased
        $button.ForeColor = Blend-Color -From $state.StartFore -To $state.TargetFore -Amount $eased

        if ($progress -ge 1) {
            $button.BackColor = $state.TargetBack
            $button.ForeColor = $state.TargetFore
            $state.AnimationTimer = $null
            $sender.Stop()
            $sender.Dispose()
        }
    })
    $timer.Start()
}

function Set-ButtonStyle {
    param(
        [System.Windows.Forms.Button]$Button,
        [System.Drawing.Color]$BackColor,
        [System.Drawing.Color]$ForeColor,
        [System.Drawing.Color]$BorderColor,
        [int]$BorderSize
    )

    if ($null -eq $Button) {
        return
    }

    $Button.BackColor = $BackColor
    $Button.ForeColor = $ForeColor
    $Button.UseVisualStyleBackColor = $false
    $Button.FlatStyle = 'Flat'
    $Button.FlatAppearance.BorderColor = $BorderColor
    $Button.FlatAppearance.BorderSize = $BorderSize
    $Button.FlatAppearance.MouseOverBackColor = Blend-Color -From $BackColor -To $BorderColor -Amount 0.40
    $Button.FlatAppearance.MouseDownBackColor = Blend-Color -From $BackColor -To $BorderColor -Amount 0.65
    $Button.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Regular)
    $Button.Padding = New-Object System.Windows.Forms.Padding(0)
    $Button.Cursor = [System.Windows.Forms.Cursors]::Hand
    Disable-ButtonFocusFrame -Button $Button
}

function Set-AnimatedButtonStyle {
    param(
        [System.Windows.Forms.Button]$Button,
        [System.Drawing.Color]$BaseBack,
        [System.Drawing.Color]$BaseFore,
        [System.Drawing.Color]$HoverBack,
        [System.Drawing.Color]$PressBack,
        [System.Drawing.Color]$BorderColor,
        [int]$BorderSize = 1
    )

    if ($null -eq $Button) {
        return
    }

    $handlersAttached = $false
    if ($Button.Tag -and ($Button.Tag.PSObject.Properties.Name -contains 'GlassButton')) {
        $handlersAttached = [bool]$Button.Tag.HandlersAttached
    }

    $Button.Tag = [pscustomobject]@{
        GlassButton = $true
        BaseBack = $BaseBack
        BaseFore = $BaseFore
        HoverBack = $HoverBack
        PressBack = $PressBack
        BorderColor = $BorderColor
        BorderSize = $BorderSize
        AnimationTimer = $null
        Step = 0
        TotalSteps = 9
        StartBack = $BaseBack
        StartFore = $BaseFore
        TargetBack = $BaseBack
        TargetFore = $BaseFore
        HandlersAttached = $handlersAttached
    }

    Set-ButtonStyle -Button $Button -BackColor $BaseBack -ForeColor $BaseFore -BorderColor $BorderColor -BorderSize $BorderSize
    $Button.Cursor = [System.Windows.Forms.Cursors]::Hand

    if (-not $handlersAttached) {
        $Button.Add_MouseEnter({
            param($sender, $e)
            Start-ButtonColorAnimation -Button $sender -BackColor $sender.Tag.HoverBack -ForeColor $sender.Tag.BaseFore
        })
        $Button.Add_MouseLeave({
            param($sender, $e)
            Start-ButtonColorAnimation -Button $sender -BackColor $sender.Tag.BaseBack -ForeColor $sender.Tag.BaseFore
        })
        $Button.Add_MouseDown({
            param($sender, $e)
            Start-ButtonColorAnimation -Button $sender -BackColor $sender.Tag.PressBack -ForeColor $sender.Tag.BaseFore
        })
        $Button.Add_MouseUp({
            param($sender, $e)
            Start-ButtonColorAnimation -Button $sender -BackColor $sender.Tag.HoverBack -ForeColor $sender.Tag.BaseFore
        })
        $Button.Tag.HandlersAttached = $true
    }
}

function Ensure-AppMenuRenderer {
    if ('CodexMenuColors' -as [type]) {
        return
    }

    Add-Type -ReferencedAssemblies 'System.Drawing', 'System.Windows.Forms' -TypeDefinition @'
using System.Drawing;
using System.Windows.Forms;

public static class CodexMenuColors {
    public static int BackArgb;
    public static int ForeArgb;
    public static int HoverArgb;
    public static int BorderArgb;
    public static int SeparatorArgb;
}

public class CodexMenuColorTable : ProfessionalColorTable {
    private Color Back { get { return Color.FromArgb(CodexMenuColors.BackArgb); } }
    private Color Hover { get { return Color.FromArgb(CodexMenuColors.HoverArgb); } }
    private Color Border { get { return Color.FromArgb(CodexMenuColors.BorderArgb); } }
    private Color Separator { get { return Color.FromArgb(CodexMenuColors.SeparatorArgb); } }

    public override Color ToolStripDropDownBackground { get { return Back; } }
    public override Color MenuBorder { get { return Border; } }
    public override Color ToolStripBorder { get { return Border; } }
    public override Color ImageMarginGradientBegin { get { return Back; } }
    public override Color ImageMarginGradientMiddle { get { return Back; } }
    public override Color ImageMarginGradientEnd { get { return Back; } }
    public override Color MenuItemSelected { get { return Hover; } }
    public override Color MenuItemSelectedGradientBegin { get { return Hover; } }
    public override Color MenuItemSelectedGradientEnd { get { return Hover; } }
    public override Color MenuItemPressedGradientBegin { get { return Hover; } }
    public override Color MenuItemPressedGradientMiddle { get { return Hover; } }
    public override Color MenuItemPressedGradientEnd { get { return Hover; } }
    public override Color MenuItemBorder { get { return Border; } }
    public override Color SeparatorDark { get { return Separator; } }
    public override Color SeparatorLight { get { return Separator; } }
}
'@
}

function Update-AppMenuWidths {
    param([System.Windows.Forms.ContextMenuStrip]$Menu)
    $width = 170
    foreach ($item in $Menu.Items) {
        if ($item -is [System.Windows.Forms.ToolStripMenuItem]) {
            $measured = [System.Windows.Forms.TextRenderer]::MeasureText($item.Text, $Menu.Font).Width
            $width = [Math]::Max($width, $measured + 70)
        }
    }
    foreach ($item in $Menu.Items) {
        if ($item -is [System.Windows.Forms.ToolStripMenuItem]) { $item.Width = $width }
    }
}

function Apply-AppMenuTheme {
    param([System.Windows.Forms.ContextMenuStrip]$Menu)

    if ($null -eq $Menu) {
        return
    }

    Ensure-AppMenuRenderer
    $menuBack = $script:Colors.Surface
    $hoverBack = Blend-Color -From $script:Colors.Surface -To $script:Colors.Border -Amount 0.55
    $separator = Blend-Color -From $script:Colors.Border -To $script:Colors.Surface -Amount 0.25
    [CodexMenuColors]::BackArgb = $menuBack.ToArgb()
    [CodexMenuColors]::ForeArgb = $script:Colors.Text.ToArgb()
    [CodexMenuColors]::HoverArgb = $hoverBack.ToArgb()
    [CodexMenuColors]::BorderArgb = $script:Colors.Border.ToArgb()
    [CodexMenuColors]::SeparatorArgb = $separator.ToArgb()

    $Menu.RenderMode = [System.Windows.Forms.ToolStripRenderMode]::Professional
    $Menu.Renderer = New-Object System.Windows.Forms.ToolStripProfessionalRenderer((New-Object CodexMenuColorTable))
    $Menu.ShowImageMargin = $false
    $Menu.ShowCheckMargin = ($Menu.Name -eq 'TrayMenu')
    $Menu.BackColor = $menuBack
    $Menu.ForeColor = $script:Colors.Text
    $Menu.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Regular)
    $Menu.Padding = New-Object System.Windows.Forms.Padding(6, 6, 6, 6)

    foreach ($item in $Menu.Items) {
        $item.BackColor = $menuBack
        $item.ForeColor = $script:Colors.Text
        $item.Font = $Menu.Font
        if ($item -is [System.Windows.Forms.ToolStripMenuItem]) {
            $item.AutoSize = $false
            $item.Height = 34
            $item.Padding = New-Object System.Windows.Forms.Padding(14, 0, 14, 0)
            $item.DisplayStyle = [System.Windows.Forms.ToolStripItemDisplayStyle]::Text
        }
    }
    Update-AppMenuWidths -Menu $Menu
}

function Apply-MainTheme {
    if ($null -eq $script:MainThemeControls) {
        return
    }

    $c = $script:MainThemeControls
    Apply-MainThemeLayout
    Set-FormThemeIdentity -Form $c.Form
    $c.Form.BackColor = $script:Colors.Background
    $c.Form.Invalidate()
    Enable-WindowGlass -Form $c.Form

    $c.Top.BackColor = $script:Colors.Blue
    $c.Top.Invalidate()
    Set-ThemedPicture -PictureBox $c.ThemeBanner -Kind 'banner'
    Set-ThemedPicture -PictureBox $c.ThemeIcon -Kind 'badge'

    Update-GlassPanel -Control $c.ClockPanel -Radius 18 -FillAlpha 150
    Update-GlassPanel -Control $c.Card -Radius 22 -FillAlpha 162

    foreach ($label in @($c.Title, $c.ThemeBadge, $c.Tip)) {
        if ($label) {
            $label.BackColor = $script:Colors.Background
        }
    }

    foreach ($label in @($c.ClockCaption, $script:ClockLabel, $script:ClockDateLabel, $c.StatusTitle, $script:StatusLabel, $script:DetailLabel)) {
        if ($label) {
            $label.BackColor = $script:Colors.Surface
        }
    }

    if ($script:DailyReminderRows) {
        foreach ($row in $script:DailyReminderRows.Values) {
            foreach ($label in @($row.TimeLabel, $row.StateLabel)) {
                if ($label) {
                    $label.BackColor = $script:Colors.Surface
                }
            }
            if ($row.TimeLabel) {
                $row.TimeLabel.ForeColor = $script:Colors.Text
            }
        }
    }

    $c.Title.ForeColor = $script:Colors.Text
    $c.ThemeBadge.Text = Get-ThemeElementText -Value $script:Config.Preferences.Theme
    $c.ThemeBadge.ForeColor = $script:Colors.Purple
    if ($c.ThemeIcon) {
        $c.ThemeIcon.BackColor = Get-ThemeImageBackColor -Theme $script:Config.Preferences.Theme
    }
    if ($c.ThemeBanner) {
        $c.ThemeBanner.BackColor = Get-ThemeImageBackColor -Theme $script:Config.Preferences.Theme
    }
    if ($script:TrayIcon) {
        $script:TrayIcon.Icon = Get-AppIcon
        $script:TrayIcon.Text = Get-ThemeWindowTitle -Theme $script:Config.Preferences.Theme
    }
    $c.ClockCaption.ForeColor = $script:Colors.Muted
    $script:ClockLabel.ForeColor = $script:Colors.Blue
    $script:ClockDateLabel.ForeColor = $script:Colors.Muted
    if ($c.StatusTitle) {
        $c.StatusTitle.ForeColor = $script:Colors.Text
    }
    if ($script:StatusLabel) {
        $script:StatusLabel.ForeColor = $script:Colors.Blue
    }
    $script:DetailLabel.ForeColor = $script:Colors.Muted
    $c.Tip.ForeColor = $script:Colors.Muted

    $neutralBack = Blend-Color -From $script:Colors.Surface -To $script:Colors.Background -Amount 0.25
    $neutralHover = Blend-Color -From $neutralBack -To $script:Colors.Border -Amount 0.55
    $neutralPress = Blend-Color -From $neutralBack -To $script:Colors.Border -Amount 0.82
    Set-AnimatedButtonStyle -Button $c.BtnCustom `
        -BaseBack $neutralBack `
        -BaseFore $script:Colors.Text `
        -HoverBack $neutralHover `
        -PressBack $neutralPress `
        -BorderColor $script:Colors.Border
    Set-AnimatedButtonStyle -Button $c.BtnSettings `
        -BaseBack $script:Colors.PurpleSoft `
        -BaseFore $script:Colors.Purple `
        -HoverBack (Blend-Color -From $script:Colors.PurpleSoft -To $script:Colors.Purple -Amount 0.18) `
        -PressBack (Blend-Color -From $script:Colors.PurpleSoft -To $script:Colors.Purple -Amount 0.32) `
        -BorderColor (Blend-Color -From $script:Colors.PurpleSoft -To $script:Colors.Purple -Amount 0.28)
    Set-AnimatedButtonStyle -Button $c.BtnPauseToday `
        -BaseBack $script:Colors.OrangeSoft `
        -BaseFore $script:Colors.Orange `
        -HoverBack (Blend-Color -From $script:Colors.OrangeSoft -To $script:Colors.Orange -Amount 0.18) `
        -PressBack (Blend-Color -From $script:Colors.OrangeSoft -To $script:Colors.Orange -Amount 0.32) `
        -BorderColor (Blend-Color -From $script:Colors.OrangeSoft -To $script:Colors.Orange -Amount 0.28)
    Set-AnimatedButtonStyle -Button $c.BtnExit `
        -BaseBack $script:Colors.Surface `
        -BaseFore $script:Colors.Text `
        -HoverBack (Blend-Color -From $script:Colors.Surface -To $script:Colors.Border -Amount 0.55) `
        -PressBack (Blend-Color -From $script:Colors.Surface -To $script:Colors.Border -Amount 0.82) `
        -BorderColor $script:Colors.Border
    if ($c.BtnCustom -and $c.BtnCustom.ContextMenuStrip) {
        Apply-AppMenuTheme -Menu $c.BtnCustom.ContextMenuStrip
    }
    if ($script:TrayIcon -and $script:TrayIcon.ContextMenuStrip) {
        Apply-AppMenuTheme -Menu $script:TrayIcon.ContextMenuStrip
    }
    Update-DailyReminderRows
}

function Apply-MainThemeLayout {
    if ($null -eq $script:MainThemeControls -or $null -eq $script:Config) {
        return
    }

    $c = $script:MainThemeControls
    $themeMode = Get-ThemeMode -Value $script:Config.Preferences.Theme

    $isKuromi = ($themeMode -eq 'Kuromi')
    $usesWideBanner = ($themeMode -eq 'Kuromi' -or $themeMode -eq 'LineDog')
    $baseW = 720
    $baseH = if ($usesWideBanner) { 530 } else { 500 }
    $minH = if ($usesWideBanner) { 520 } else { 460 }
    $c.Form.MinimumSize = New-Object System.Drawing.Size(680, $minH)

    $w = [Math]::Max($c.Form.ClientSize.Width, 680)
    $h = [Math]::Max($c.Form.ClientSize.Height, $minH)
    $scale = [Math]::Min(($w / $baseW), ($h / $baseH))
    $scale = [Math]::Max(1.0, [Math]::Min(1.55, $scale))
    $layoutW = [int][Math]::Round($baseW * $scale)
    $layoutH = [int][Math]::Round($baseH * $scale)
    $offsetX = [Math]::Max(0, [int][Math]::Floor(($w - $layoutW) / 2))
    $offsetY = [Math]::Max(0, [int][Math]::Floor(($h - $layoutH) / 2))

    function Convert-MainLayoutValue {
        param([double]$Value)
        return [int][Math]::Round($Value * $scale)
    }

    function New-MainLayoutPoint {
        param(
            [double]$X,
            [double]$Y
        )
        return (New-Object System.Drawing.Point(($offsetX + (Convert-MainLayoutValue $X)), ($offsetY + (Convert-MainLayoutValue $Y))))
    }

    function New-MainLayoutSize {
        param(
            [double]$Width,
            [double]$Height
        )
        return (New-Object System.Drawing.Size((Convert-MainLayoutValue $Width), (Convert-MainLayoutValue $Height)))
    }

    function New-MainScaledPoint {
        param(
            [double]$X,
            [double]$Y
        )
        return (New-Object System.Drawing.Point((Convert-MainLayoutValue $X), (Convert-MainLayoutValue $Y)))
    }

    function Set-MainLayoutFont {
        param(
            [System.Windows.Forms.Control]$Control,
            [double]$Size,
            [System.Drawing.FontStyle]$Style = [System.Drawing.FontStyle]::Regular
        )
        if ($null -eq $Control) {
            return
        }

        $fontSize = [Math]::Max(8, [Math]::Min(24, ($Size * $scale)))
        $Control.Font = New-Object System.Drawing.Font('Segoe UI', $fontSize, $Style)
    }

    $c.ThemeBanner.BorderStyle = [System.Windows.Forms.BorderStyle]::None
    $c.ThemeIcon.BorderStyle = [System.Windows.Forms.BorderStyle]::None
    if ($c.Top) {
        $c.Top.Height = 0
    }

    if ($usesWideBanner) {
        $c.ThemeBanner.Location = New-MainLayoutPoint 28 14
        $c.ThemeBanner.Size = New-MainLayoutSize 660 86
        $c.ThemeIcon.Location = New-MainLayoutPoint 28 108
        $c.ClockPanel.Location = New-MainLayoutPoint 478 110
        $c.ThemeBadge.Location = New-MainLayoutPoint 108 118
        $cardY = 182
        $cardH = 216
        $buttonY = 422
        $tipY = 488
    }
    else {
        $c.ThemeBanner.Location = New-MainLayoutPoint 378 86
        $c.ThemeBanner.Size = New-MainLayoutSize 310 22
        $c.ThemeIcon.Location = New-MainLayoutPoint 28 26
        $c.ClockPanel.Location = New-MainLayoutPoint 478 28
        $c.ThemeBadge.Location = New-MainLayoutPoint 108 38
        $cardY = 112
        $cardH = 220
        $buttonY = 356
        $tipY = 422
    }

    $c.ThemeIcon.Size = New-MainLayoutSize 64 64
    $c.ClockPanel.Size = New-MainLayoutSize 210 58
    $c.Card.Location = New-MainLayoutPoint 28 $cardY
    $c.Card.Size = New-MainLayoutSize 660 $cardH
    $scaledCardH = $c.Card.Height

    if ($script:StatusLabel) {
        $script:StatusLabel.Location = New-MainScaledPoint 20 18
        Set-MainLayoutFont -Control $script:StatusLabel -Size 12
    }
    if ($script:DetailLabel) {
        $script:DetailLabel.Location = New-MainScaledPoint 20 ($cardH - 32)
        $script:DetailLabel.Size = New-MainLayoutSize 620 28
        Set-MainLayoutFont -Control $script:DetailLabel -Size 10
    }

    if ($script:DailyReminderRows) {
        $rowTops = @(74, 104, 134)
        $index = 0
        foreach ($name in 'Lunch', 'Dinner', 'Overtime') {
            if (-not $script:DailyReminderRows.ContainsKey($name)) {
                continue
            }

            $row = $script:DailyReminderRows[$name]
            $top = $rowTops[$index]
            $row.TimeLabel.Location = New-MainScaledPoint 20 $top
            $row.TimeLabel.Size = New-MainLayoutSize 190 26
            $row.StateLabel.Location = New-MainScaledPoint 226 $top
            $row.StateLabel.Size = New-MainLayoutSize 250 26
            $row.ToggleButton.Location = New-MainScaledPoint 548 ($top - 1)
            $row.ToggleButton.Size = New-MainLayoutSize 92 28
            Set-MainLayoutFont -Control $row.TimeLabel -Size 10.5
            Set-MainLayoutFont -Control $row.StateLabel -Size 9.5
            Set-MainLayoutFont -Control $row.ToggleButton -Size 9
            $index++
        }
    }

    $c.BtnCustom.Location = New-MainLayoutPoint 602 $buttonY
    foreach ($button in @($c.BtnCustom)) {
        if ($button) {
            $button.Size = New-MainLayoutSize 86 34
            Set-MainLayoutFont -Control $button -Size 8.6
        }
    }

    if ($c.StatusTitle) {
        $c.StatusTitle.Location = New-MainScaledPoint 20 18
        Set-MainLayoutFont -Control $c.StatusTitle -Size 11 -Style ([System.Drawing.FontStyle]::Bold)
    }
    if ($c.Title) {
        $c.Title.Location = if ($usesWideBanner) { New-MainLayoutPoint 108 92 } else { New-MainLayoutPoint 28 30 }
        Set-MainLayoutFont -Control $c.Title -Size 22 -Style ([System.Drawing.FontStyle]::Bold)
    }
    if ($c.ThemeBadge) {
        Set-MainLayoutFont -Control $c.ThemeBadge -Size 9.5 -Style ([System.Drawing.FontStyle]::Bold)
    }
    if ($c.ClockCaption) {
        $c.ClockCaption.Location = New-MainScaledPoint 14 10
        $c.ClockCaption.Size = New-MainLayoutSize 70 22
        Set-MainLayoutFont -Control $c.ClockCaption -Size 9
    }
    if ($script:ClockLabel) {
        $script:ClockLabel.Location = New-MainScaledPoint 88 6
        $script:ClockLabel.Size = New-MainLayoutSize 108 26
        Set-MainLayoutFont -Control $script:ClockLabel -Size 15 -Style ([System.Drawing.FontStyle]::Bold)
    }
    if ($script:ClockDateLabel) {
        $script:ClockDateLabel.Location = New-MainScaledPoint 14 34
        $script:ClockDateLabel.Size = New-MainLayoutSize 182 18
        Set-MainLayoutFont -Control $script:ClockDateLabel -Size 8.5
    }

    $hiddenX = $w + 40
    $c.BtnSettings.Location = New-Object System.Drawing.Point($hiddenX, (Convert-MainLayoutValue $buttonY))
    $c.BtnExit.Location = New-Object System.Drawing.Point($hiddenX, (Convert-MainLayoutValue $buttonY))
    $c.BtnPauseToday.Location = New-Object System.Drawing.Point($hiddenX, (Convert-MainLayoutValue ($buttonY + 56)))
    $c.Tip.Location = New-MainLayoutPoint 28 $tipY
    Set-MainLayoutFont -Control $c.Tip -Size 9

    if ($c.Card.Height -lt $scaledCardH) {
        $c.Card.Height = $scaledCardH
    }
}

function Get-StartupShortcutPath {
    $startupDir = [Environment]::GetFolderPath([Environment+SpecialFolder]::Startup)
    return (Join-Path $startupDir ($script:AppName + '.lnk'))
}

function Get-WorkScheduleMode {
    param([string]$Value)

    switch ([string]$Value) {
        'SingleRest' { return 'SingleRest' }
        'BigSmall' { return 'BigSmall' }
        default { return 'DoubleRest' }
    }
}

function Get-WeekendDay {
    param(
        [string]$Value,
        [string]$Default = 'Sunday'
    )

    switch ([string]$Value) {
        'Saturday' { return 'Saturday' }
        'Sunday' { return 'Sunday' }
        default {
            if ($Default -eq 'Saturday') {
                return 'Saturday'
            }
            return 'Sunday'
        }
    }
}

function Get-WeekendDayText {
    param([string]$Value)

    if ((Get-WeekendDay -Value $Value -Default 'Sunday') -eq 'Saturday') {
        return '周六'
    }
    return '周日'
}

function Get-WeekMonday {
    param([datetime]$Date)

    $dayOfWeek = [int]$Date.DayOfWeek
    $mondayOffset = if ($dayOfWeek -eq 0) { -6 } else { -($dayOfWeek - 1) }
    return $Date.Date.AddDays($mondayOffset)
}

function Get-WorkSchedule {
    if ($null -eq $script:Config -or $null -eq $script:Config.Preferences -or -not ($script:Config.Preferences.PSObject.Properties.Name -contains 'WorkSchedule')) {
        return (Get-DefaultConfig).Preferences.WorkSchedule
    }

    $work = $script:Config.Preferences.WorkSchedule
    if ($null -eq $work) {
        return (Get-DefaultConfig).Preferences.WorkSchedule
    }

    $work.Mode = Get-WorkScheduleMode -Value $work.Mode
    $work.SingleRestDay = Get-WeekendDay -Value $work.SingleRestDay -Default 'Sunday'
    $work.BigSmallWorkDay = Get-WeekendDay -Value $work.BigSmallWorkDay -Default 'Saturday'
    return $work
}

function Get-WorkScheduleText {
    $work = Get-WorkSchedule
    switch (Get-WorkScheduleMode -Value $work.Mode) {
        'SingleRest' {
            return ('工作制：单休（{0}休）' -f (Get-WeekendDayText -Value $work.SingleRestDay))
        }
        'BigSmall' {
            return ('工作制：大小周（小周{0}上班）' -f (Get-WeekendDayText -Value $work.BigSmallWorkDay))
        }
        default {
            return '工作制：双休'
        }
    }
}

function Test-WorkDate {
    param([datetime]$Date)

    $date = $Date.Date
    $dow = $date.DayOfWeek
    if ($dow -ne [System.DayOfWeek]::Saturday -and $dow -ne [System.DayOfWeek]::Sunday) {
        return $true
    }

    $work = Get-WorkSchedule
    switch (Get-WorkScheduleMode -Value $work.Mode) {
        'SingleRest' {
            $restDay = Get-WeekendDay -Value $work.SingleRestDay -Default 'Sunday'
            if ($restDay -eq 'Saturday') {
                return ($dow -eq [System.DayOfWeek]::Sunday)
            }
            return ($dow -eq [System.DayOfWeek]::Saturday)
        }
        'BigSmall' {
            $anchor = $null
            if (-not [string]::IsNullOrWhiteSpace([string]$work.BigSmallAnchorMonday)) {
                try {
                    $anchor = [datetime]::ParseExact([string]$work.BigSmallAnchorMonday, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
                }
                catch {
                    $anchor = $null
                }
            }
            if ($null -eq $anchor) {
                $anchor = Get-WeekMonday -Date (Get-Date)
            }

            $weekOffset = [int][Math]::Floor(((Get-WeekMonday -Date $date) - $anchor.Date).TotalDays / 7)
            $isSmallWeek = ($weekOffset % 2 -eq 0)
            if (-not $isSmallWeek) {
                return $false
            }

            $workDay = Get-WeekendDay -Value $work.BigSmallWorkDay -Default 'Saturday'
            if ($workDay -eq 'Sunday') {
                return ($dow -eq [System.DayOfWeek]::Sunday)
            }
            return ($dow -eq [System.DayOfWeek]::Saturday)
        }
        default {
            return $false
        }
    }
}

function Test-AutoStartEnabled {
    return (Test-Path -LiteralPath (Get-StartupShortcutPath) -PathType Leaf)
}

function Set-AutoStartEnabled {
    param([bool]$Enabled)

    $shortcutPath = Get-StartupShortcutPath
    if (-not $Enabled) {
        if (Test-Path -LiteralPath $shortcutPath) {
            Remove-Item -LiteralPath $shortcutPath -Force
        }
        return
    }

    $launcherPath = Join-Path $script:BaseDir 'meal-reminder.vbs'
    if (-not (Test-Path -LiteralPath $launcherPath -PathType Leaf)) {
        throw '找不到启动脚本 meal-reminder.vbs。'
    }

    $wscriptPath = Join-Path $env:SystemRoot 'System32\wscript.exe'
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = $wscriptPath
    $shortcut.Arguments = '"' + $launcherPath + '"'
    $shortcut.WorkingDirectory = $script:BaseDir
    $shortcut.WindowStyle = 7
    $shortcut.Description = $script:AppName
    $shortcut.Save()
    [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shortcut)
    [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell)
}

function Get-DefaultConfig {
    return [pscustomobject]@{
        Version = 11
        Mode = 'Company'
        Preferences = [pscustomobject]@{
            Theme = 'Light'
            SoundEnabled = $false
            StrongPopup = $false
            StickyNote = [pscustomobject]@{
                Enabled = $true
                Text = ''
                Items = @()
                TopMost = $true
                X = $null
                Y = $null
                Width = 300
                Height = 230
            }
            Window = [pscustomobject]@{
                Width = 750
                Height = 560
            }
            Icon = [pscustomobject]@{
                Mode = 'FollowTheme'
                BuiltIn = ''
                CustomPath = ''
            }
            FocusDoNotDisturb = [pscustomobject]@{
                Enabled = $false
                IdleSeconds = 60
                MaxDelayMinutes = 10
            }
            WorkSchedule = [pscustomobject]@{
                Mode = 'DoubleRest'
                SingleRestDay = 'Sunday'
                BigSmallWorkDay = 'Saturday'
                BigSmallAnchorMonday = $null
            }
        }
        SingleReminder = [pscustomobject]@{
            Enabled = $false
            At = $null
            Triggered = $false
            ScheduleMode = 'Relative'
            Label = '单次提醒'
            Message = '你设置的单次提醒时间到了。'
        }
        SnoozeReminder = [pscustomobject]@{
            Enabled = $false
            Until = $null
            Title = ''
            Message = ''
            KeyName = ''
        }
        TodayPause = [pscustomobject]@{
            Enabled = $false
            Until = $null
        }
        DailyReminders = [pscustomobject]@{
            Lunch = [pscustomobject]@{
                Enabled = $true
                Time = '11:27'
                Title = '午饭时间到'
                Message = '中午 11:27 到啦，先去吃饭。'
                MessageMode = 'Default'
                CustomMessage = ''
                LastFiredDate = $null
                UsedRandomMessages = @()
            }
            Dinner = [pscustomobject]@{
                Enabled = $true
                Time = '17:37'
                Title = '晚饭时间到'
                Message = '下午 17:37 到啦，去吃晚饭。'
                MessageMode = 'Default'
                CustomMessage = ''
                LastFiredDate = $null
                UsedRandomMessages = @()
            }
            Overtime = [pscustomobject]@{
                Enabled = $true
                Time = '20:58'
                Title = '加班结束'
                Message = '晚上 20:58 到啦，今天可以收工了。'
                MessageMode = 'Default'
                CustomMessage = ''
                LastFiredDate = $null
                UsedRandomMessages = @()
            }
        }
        CustomReminders = @()
    }
}

function Merge-Config {
    param([object]$Loaded)

    $default = Get-DefaultConfig
    if ($null -eq $Loaded) {
        return $default
    }

    $loadedVersion = 0
    if ($Loaded.PSObject.Properties.Name -contains 'Version') {
        try {
            $loadedVersion = [int]$Loaded.Version
        }
        catch {
            $loadedVersion = 0
        }
    }

    if ($Loaded.PSObject.Properties.Name -contains 'Mode' -and $Loaded.Mode) {
        $default.Mode = [string]$Loaded.Mode
    }

    if ($Loaded.PSObject.Properties.Name -contains 'Preferences' -and $Loaded.Preferences) {
        if ($Loaded.Preferences.PSObject.Properties.Name -contains 'Theme') {
            $default.Preferences.Theme = Get-ThemeMode -Value $Loaded.Preferences.Theme
        }
        if ($Loaded.Preferences.PSObject.Properties.Name -contains 'SoundEnabled') {
            $default.Preferences.SoundEnabled = [bool]$Loaded.Preferences.SoundEnabled
        }
        if ($Loaded.Preferences.PSObject.Properties.Name -contains 'StrongPopup') {
            $default.Preferences.StrongPopup = [bool]$Loaded.Preferences.StrongPopup
        }
        if ($Loaded.Preferences.PSObject.Properties.Name -contains 'StickyNote' -and $Loaded.Preferences.StickyNote) {
            $note = $Loaded.Preferences.StickyNote
            if ($note.PSObject.Properties.Name -contains 'Enabled') { $default.Preferences.StickyNote.Enabled = [bool]$note.Enabled }
            if ($note.PSObject.Properties.Name -contains 'Text') { $default.Preferences.StickyNote.Text = [string]$note.Text }
            if ($note.PSObject.Properties.Name -contains 'TopMost') { $default.Preferences.StickyNote.TopMost = [bool]$note.TopMost }
            if ($note.PSObject.Properties.Name -contains 'Items' -and $null -ne $note.Items) {
                $items = @()
                foreach ($item in @($note.Items)) {
                    if ($null -eq $item -or -not ($item.PSObject.Properties.Name -contains 'Text')) { continue }
                    $id = if ($item.PSObject.Properties.Name -contains 'Id' -and $item.Id) { [string]$item.Id } else { [guid]::NewGuid().ToString('N') }
                    $priority = if ($item.PSObject.Properties.Name -contains 'Priority' -and $item.Priority -in @('High', 'Normal', 'Low')) { [string]$item.Priority } else { 'Normal' }
                    $items += [pscustomobject]@{ Id = $id; Text = [string]$item.Text; Priority = $priority }
                }
                $default.Preferences.StickyNote.Items = $items
            }
            elseif (-not [string]::IsNullOrWhiteSpace([string]$default.Preferences.StickyNote.Text)) {
                $items = @()
                foreach ($line in ($default.Preferences.StickyNote.Text -split "`r?`n")) {
                    if (-not [string]::IsNullOrWhiteSpace($line)) { $items += [pscustomobject]@{ Id = [guid]::NewGuid().ToString('N'); Text = $line.Trim(); Priority = 'Normal' } }
                }
                $default.Preferences.StickyNote.Items = $items
            }
            foreach ($prop in 'X', 'Y') {
                if ($note.PSObject.Properties.Name -contains $prop -and $null -ne $note.$prop) {
                    try { $default.Preferences.StickyNote.$prop = [int]$note.$prop } catch { }
                }
            }
            foreach ($prop in 'Width', 'Height') {
                if ($note.PSObject.Properties.Name -contains $prop) {
                    try { $default.Preferences.StickyNote.$prop = [Math]::Max(200, [Math]::Min(1000, [int]$note.$prop)) } catch { }
                }
            }
        }
        if ($Loaded.Preferences.PSObject.Properties.Name -contains 'Window' -and $Loaded.Preferences.Window) {
            $window = $Loaded.Preferences.Window
            if ($window.PSObject.Properties.Name -contains 'Width') {
                $default.Preferences.Window.Width = [Math]::Max(680, [Math]::Min(1400, [int]$window.Width))
            }
            if ($window.PSObject.Properties.Name -contains 'Height') {
                $default.Preferences.Window.Height = [Math]::Max(520, [Math]::Min(1000, [int]$window.Height))
            }
        }
        if ($Loaded.Preferences.PSObject.Properties.Name -contains 'Icon' -and $Loaded.Preferences.Icon) {
            $icon = $Loaded.Preferences.Icon
            if ($icon.PSObject.Properties.Name -contains 'Mode' -and ([string]$icon.Mode) -in @('FollowTheme', 'BuiltIn', 'Custom')) {
                $default.Preferences.Icon.Mode = [string]$icon.Mode
            }
            if ($icon.PSObject.Properties.Name -contains 'BuiltIn') {
                $default.Preferences.Icon.BuiltIn = [string]$icon.BuiltIn
            }
            if ($icon.PSObject.Properties.Name -contains 'CustomPath') {
                $default.Preferences.Icon.CustomPath = [string]$icon.CustomPath
            }
        }
        if ($Loaded.Preferences.PSObject.Properties.Name -contains 'FocusDoNotDisturb' -and $Loaded.Preferences.FocusDoNotDisturb) {
            $focus = $Loaded.Preferences.FocusDoNotDisturb
            if ($focus.PSObject.Properties.Name -contains 'Enabled') {
                $default.Preferences.FocusDoNotDisturb.Enabled = [bool]$focus.Enabled
            }
            if ($focus.PSObject.Properties.Name -contains 'IdleSeconds') {
                $default.Preferences.FocusDoNotDisturb.IdleSeconds = [Math]::Max(3, [Math]::Min(60, [int]$focus.IdleSeconds))
            }
            if ($focus.PSObject.Properties.Name -contains 'MaxDelayMinutes') {
                $default.Preferences.FocusDoNotDisturb.MaxDelayMinutes = [Math]::Max(1, [Math]::Min(120, [int]$focus.MaxDelayMinutes))
            }
        }
        if ($Loaded.Preferences.PSObject.Properties.Name -contains 'WorkSchedule' -and $Loaded.Preferences.WorkSchedule) {
            $work = $Loaded.Preferences.WorkSchedule
            if ($work.PSObject.Properties.Name -contains 'Mode') {
                $default.Preferences.WorkSchedule.Mode = Get-WorkScheduleMode -Value $work.Mode
            }
            if ($work.PSObject.Properties.Name -contains 'SingleRestDay') {
                $default.Preferences.WorkSchedule.SingleRestDay = Get-WeekendDay -Value $work.SingleRestDay -Default 'Sunday'
            }
            if ($work.PSObject.Properties.Name -contains 'BigSmallWorkDay') {
                $default.Preferences.WorkSchedule.BigSmallWorkDay = Get-WeekendDay -Value $work.BigSmallWorkDay -Default 'Saturday'
            }
            if ($work.PSObject.Properties.Name -contains 'BigSmallAnchorMonday') {
                $default.Preferences.WorkSchedule.BigSmallAnchorMonday = $work.BigSmallAnchorMonday
            }
        }
    }

    if ($Loaded.PSObject.Properties.Name -contains 'SingleReminder' -and $Loaded.SingleReminder) {
        foreach ($prop in 'Enabled', 'At', 'Triggered', 'ScheduleMode', 'Label', 'Message') {
            if ($Loaded.SingleReminder.PSObject.Properties.Name -contains $prop) {
                $default.SingleReminder.$prop = $Loaded.SingleReminder.$prop
            }
        }
    }

    if ($Loaded.PSObject.Properties.Name -contains 'SnoozeReminder' -and $Loaded.SnoozeReminder) {
        foreach ($prop in 'Enabled', 'Until', 'Title', 'Message', 'KeyName') {
            if ($Loaded.SnoozeReminder.PSObject.Properties.Name -contains $prop) {
                $default.SnoozeReminder.$prop = $Loaded.SnoozeReminder.$prop
            }
        }
    }

    if ($Loaded.PSObject.Properties.Name -contains 'TodayPause' -and $Loaded.TodayPause) {
        foreach ($prop in 'Enabled', 'Until') {
            if ($Loaded.TodayPause.PSObject.Properties.Name -contains $prop) {
                $default.TodayPause.$prop = $Loaded.TodayPause.$prop
            }
        }
    }

    if ($Loaded.PSObject.Properties.Name -contains 'DailyReminders' -and $Loaded.DailyReminders) {
        foreach ($name in 'Lunch', 'Dinner', 'Overtime') {
            if ($Loaded.DailyReminders.PSObject.Properties.Name -contains $name) {
                foreach ($prop in 'Enabled', 'Time', 'Title', 'Message', 'MessageMode', 'CustomMessage', 'LastFiredDate', 'UsedRandomMessages') {
                    if ($Loaded.DailyReminders.$name.PSObject.Properties.Name -contains $prop) {
                        $default.DailyReminders.$name.$prop = $Loaded.DailyReminders.$name.$prop
                    }
                }
            }
        }
    }

    if ($loadedVersion -lt 4) {
        foreach ($name in 'Lunch', 'Dinner', 'Overtime') {
            $default.DailyReminders.$name.Enabled = $true
        }
    }

    if ($Loaded.PSObject.Properties.Name -contains 'CustomReminders' -and $Loaded.CustomReminders) {
        $customItems = New-Object System.Collections.Generic.List[object]
        foreach ($item in @($Loaded.CustomReminders)) {
            if ($null -eq $item) {
                continue
            }

            $atText = if ($item.PSObject.Properties.Name -contains 'At') { [string]$item.At } else { '' }
            $atValue = $null
            if (-not [string]::IsNullOrWhiteSpace($atText)) {
                $atValue = Ensure-DateTime $atText
                if ($null -eq $atValue) {
                    $atText = ''
                }
            }

            $timeText = if ($item.PSObject.Properties.Name -contains 'Time') { [string]$item.Time } else { '' }
            if ($null -eq $atValue) {
                try {
                    [void](Get-TimeOfDay -Value $timeText)
                }
                catch {
                    continue
                }
            }
            elseif ([string]::IsNullOrWhiteSpace($timeText)) {
                $timeText = $atValue.ToString('HH:mm')
            }

            $idText = if ($item.PSObject.Properties.Name -contains 'Id' -and -not [string]::IsNullOrWhiteSpace([string]$item.Id)) {
                [string]$item.Id
            }
            else {
                [guid]::NewGuid().ToString('N')
            }

            $titleText = if ($item.PSObject.Properties.Name -contains 'Title' -and -not [string]::IsNullOrWhiteSpace([string]$item.Title)) {
                [string]$item.Title
            }
            else {
                '自定义提醒'
            }

            $messageText = if ($item.PSObject.Properties.Name -contains 'Message' -and -not [string]::IsNullOrWhiteSpace([string]$item.Message)) {
                [string]$item.Message
            }
            else {
                '你设置的自定义提醒时间到了。'
            }

            $enabledValue = $true
            if ($item.PSObject.Properties.Name -contains 'Enabled') {
                $enabledValue = [bool]$item.Enabled
            }

            $lastFiredValue = $null
            if ($item.PSObject.Properties.Name -contains 'LastFiredDate') {
                $lastFiredValue = $item.LastFiredDate
            }

            $strongValue = $false
            if ($item.PSObject.Properties.Name -contains 'Strong') {
                $strongValue = [bool]$item.Strong
            }

            $soundValue = $false
            if ($item.PSObject.Properties.Name -contains 'Sound') {
                $soundValue = [bool]$item.Sound
            }

            $repeatMinutesValue = 0
            if ($item.PSObject.Properties.Name -contains 'RepeatMinutes') {
                try {
                    $repeatMinutesValue = [Math]::Max(0, [int]$item.RepeatMinutes)
                }
                catch {
                    $repeatMinutesValue = 0
                }
            }

            $customItems.Add([pscustomobject]@{
                Id = $idText
                Enabled = $enabledValue
                At = if ($null -ne $atValue) { $atValue.ToString('o') } else { $null }
                Time = $timeText
                Title = $titleText
                Message = $messageText
                LastFiredDate = $lastFiredValue
                Strong = $strongValue
                Sound = $soundValue
                RepeatMinutes = $repeatMinutesValue
            })
        }
        $default.CustomReminders = @($customItems)
    }

    return $default
}

function Read-Utf8Text {
    param([string]$Path)
    return [System.IO.File]::ReadAllText($Path, $script:Utf8NoBom)
}

function Write-Utf8Text {
    param(
        [string]$Path,
        [string]$Text
    )
    [System.IO.File]::WriteAllText($Path, $Text, $script:Utf8NoBom)
}

function Add-Utf8Line {
    param(
        [string]$Path,
        [string]$Text
    )
    [System.IO.File]::AppendAllText($Path, $Text + [Environment]::NewLine, $script:Utf8NoBom)
}

function Initialize-MealStatsStorage {
    if (Test-Path -LiteralPath $script:StatsPath -PathType Leaf) {
        return
    }

    $sourceLines = New-Object System.Collections.Generic.List[string]
    foreach ($path in @($script:LegacyLogPath, $script:LogPath)) {
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
            continue
        }

        try {
            foreach ($line in ((Read-Utf8Text -Path $path) -split "\r\n|\n|\r")) {
                if ($line -match '^\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}:\d{2}\s+\[INFO\]\s+(DailyFired|SnoozeSet)\s+-\s+') {
                    $sourceLines.Add($line)
                }
            }
        }
        catch {
        }
    }

    if ($sourceLines.Count -gt 0) {
        Write-Utf8Text -Path $script:StatsPath -Text (($sourceLines -join [Environment]::NewLine) + [Environment]::NewLine)
    }
    else {
        if (-not (Test-Path -LiteralPath $script:StatsPath -PathType Leaf)) {
            Write-Utf8Text -Path $script:StatsPath -Text ''
        }
    }
}

function Add-MealStatsLine {
    param([string]$Line)

    if ([string]::IsNullOrWhiteSpace($Line)) {
        return
    }

    try {
        if (-not (Test-Path -LiteralPath $script:StatsPath -PathType Leaf)) {
            [System.IO.File]::WriteAllText($script:StatsPath, '', $script:Utf8NoBom)
        }
        Add-Utf8Line -Path $script:StatsPath -Text $Line
    }
    catch {
    }
}

function Initialize-AppStorage {
    foreach ($dir in @($script:AppDataRoot, $script:ConfigDir, $script:LogDir, $script:StateDir)) {
        if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
    }

    Initialize-MealStatsStorage

    if ((-not (Test-Path -LiteralPath $script:ConfigPath -PathType Leaf)) -and (Test-Path -LiteralPath $script:LegacyConfigPath -PathType Leaf)) {
        try {
            Move-Item -LiteralPath $script:LegacyConfigPath -Destination $script:ConfigPath -Force
        }
        catch {
            Copy-Item -LiteralPath $script:LegacyConfigPath -Destination $script:ConfigPath -Force
        }
    }
}

function Load-Config {
    Initialize-AppStorage
    if (Test-Path -LiteralPath $script:ConfigPath) {
        try {
            $raw = Read-Utf8Text -Path $script:ConfigPath
            if ([string]::IsNullOrWhiteSpace($raw)) {
                return Get-DefaultConfig
            }
            return (Merge-Config -Loaded (ConvertFrom-Json -InputObject $raw))
        }
        catch {
            Write-AppLog -Event 'ConfigLoadFailed' -Message $_.Exception.Message -Level 'ERROR'
            return Get-DefaultConfig
        }
    }

    return Get-DefaultConfig
}

function Save-Config {
    Initialize-AppStorage
    $json = $script:Config | ConvertTo-Json -Depth 8
    Write-Utf8Text -Path $script:ConfigPath -Text $json
}

function Get-MainWindowClientSize {
    $width = 750
    $height = 560

    if ($script:Config -and $script:Config.Preferences -and ($script:Config.Preferences.PSObject.Properties.Name -contains 'Window') -and $script:Config.Preferences.Window) {
        $window = $script:Config.Preferences.Window
        if ($window.PSObject.Properties.Name -contains 'Width') {
            $width = [int]$window.Width
        }
        if ($window.PSObject.Properties.Name -contains 'Height') {
            $height = [int]$window.Height
        }
    }

    $width = [Math]::Max(680, [Math]::Min(1400, $width))
    $height = [Math]::Max(520, [Math]::Min(1000, $height))
    return (New-Object System.Drawing.Size($width, $height))
}

function Save-MainWindowClientSize {
    param([System.Windows.Forms.Form]$Form)

    if ($null -eq $Form -or $Form.IsDisposed -or $null -eq $script:Config -or $null -eq $script:Config.Preferences) {
        return
    }

    if ($Form.WindowState -ne [System.Windows.Forms.FormWindowState]::Normal) {
        return
    }

    $width = [Math]::Max(680, [Math]::Min(1400, [int]$Form.ClientSize.Width))
    $height = [Math]::Max(520, [Math]::Min(1000, [int]$Form.ClientSize.Height))

    if (-not ($script:Config.Preferences.PSObject.Properties.Name -contains 'Window') -or $null -eq $script:Config.Preferences.Window) {
        $script:Config.Preferences | Add-Member -MemberType NoteProperty -Name Window -Value ([pscustomobject]@{ Width = $width; Height = $height }) -Force
    }
    else {
        $script:Config.Preferences.Window | Add-Member -MemberType NoteProperty -Name Width -Value $width -Force
        $script:Config.Preferences.Window | Add-Member -MemberType NoteProperty -Name Height -Value $height -Force
    }

    Save-Config
}

function Write-AppLog {
    param(
        [string]$Event,
        [string]$Message,
        [ValidateSet('INFO', 'WARN', 'ERROR')] [string]$Level = 'INFO'
    )

    try {
        Initialize-AppStorage
        $safeEvent = if ([string]::IsNullOrWhiteSpace($Event)) { 'General' } else { $Event.Trim() }
        $safeMessage = if ($null -eq $Message) { '' } else { ($Message -replace "(`r`n|`n|`r)", ' ').Trim() }
        $line = '{0} [{1}] {2} - {3}' -f ([datetime]::Now.ToString('yyyy-MM-dd HH:mm:ss')), $Level, $safeEvent, $safeMessage
        Add-Utf8Line -Path $script:LogPath -Text $line
        if ($safeEvent -in @('DailyFired', 'SnoozeSet')) {
            Add-MealStatsLine -Line $line
        }
    }
    catch {
    }
}

function Get-RecentLogText {
    param([int]$Tail = 120)

    if (-not (Test-Path -LiteralPath $script:LogPath)) {
        return '暂无日志。'
    }

    try {
        return ((Read-Utf8Text -Path $script:LogPath) -split "\r\n|\n|\r" | Select-Object -Last $Tail) -join [Environment]::NewLine
    }
    catch {
        return ('读取日志失败：{0}' -f $_.Exception.Message)
    }
}

function Ensure-DateTime {
    param([object]$Value)
    if ($null -eq $Value -or $Value -eq '') {
        return $null
    }
    try {
        return [datetime]::Parse($Value.ToString())
    }
    catch {
        return $null
    }
}

function Get-TimeOfDay {
    param([string]$Value)
    return [datetime]::ParseExact($Value, 'HH:mm', [System.Globalization.CultureInfo]::InvariantCulture).TimeOfDay
}

function Get-ScheduledDateTime {
    param([string]$TimeText)
    return ([datetime]::Today).Add((Get-TimeOfDay -Value $TimeText))
}

function Get-SnoozeUntil {
    if ($null -eq $script:Config -or $null -eq $script:Config.SnoozeReminder) {
        return $null
    }

    return Ensure-DateTime $script:Config.SnoozeReminder.Until
}

function Test-SnoozeActive {
    param([datetime]$Now = ([datetime]::Now))

    if ($null -eq $script:Config -or $null -eq $script:Config.SnoozeReminder) {
        return $false
    }

    if (-not [bool]$script:Config.SnoozeReminder.Enabled) {
        return $false
    }

    $until = Get-SnoozeUntil
    return ($null -ne $until -and $until -gt $Now)
}

function Set-SnoozeReminder {
    param(
        [string]$TitleText,
        [string]$MessageText,
        [string]$KeyName,
        [int]$Minutes
    )

    $until = ([datetime]::Now).AddMinutes($Minutes)
    $script:Config.SnoozeReminder.Enabled = $true
    $script:Config.SnoozeReminder.Until = $until.ToString('o')
    $script:Config.SnoozeReminder.Title = $TitleText
    $script:Config.SnoozeReminder.Message = $MessageText
    $script:Config.SnoozeReminder.KeyName = $KeyName
    Save-Config
    Update-MainStatus
    Write-AppLog -Event 'SnoozeSet' -Message ('Key={0} | {1} 贪睡 {2} 分钟，到 {3:yyyy-MM-dd HH:mm:ss}' -f $KeyName, $TitleText, $Minutes, $until)
    Show-Toast -Message ('已贪睡 {0} 分钟，{1:HH:mm} 再提醒' -f $Minutes, $until) -Accent $script:Colors.Orange
}

function Get-SingleReminderTimeOfDay {
    param([string]$At)
    if ([string]::IsNullOrWhiteSpace($At)) { return $null }
    if ($At.Length -eq 5 -and $At[2] -eq ':') {
        try { return Get-TimeOfDay -Value $At } catch { return $null }
    }
    $dt = Ensure-DateTime $At
    if ($null -eq $dt) { return $null }
    return $dt.TimeOfDay
}

function ConvertTo-SingleReminderDateTime {
    param(
        [object]$At,
        [datetime]$BaseNow = ([datetime]::Now)
    )

    if ($null -eq $At -or [string]::IsNullOrWhiteSpace($At.ToString())) {
        return $null
    }

    $text = $At.ToString()
    if ($text.Length -eq 5 -and $text[2] -eq ':') {
        try {
            $tod = Get-TimeOfDay -Value $text
        }
        catch {
            return $null
        }

        $candidate = $BaseNow.Date.Add($tod)
        if ($candidate -le $BaseNow) {
            $candidate = $candidate.AddDays(1)
        }
        return $candidate
    }

    $dt = Ensure-DateTime $text
    if ($null -ne $dt) {
        return $dt
    }

    return $null
}

function Get-SingleReminderScheduleMode {
    param([object]$Value)

    if ($null -eq $Value) {
        return 'Relative'
    }

    switch ($Value.ToString()) {
        'ClockTime' { return 'ClockTime' }
        default { return 'Relative' }
    }
}

function Get-SingleReminderCandidate {
    param(
        [int]$Hour,
        [int]$Minute,
        [string]$ScheduleMode,
        [datetime]$BaseNow
    )

    if ((Get-SingleReminderScheduleMode -Value $ScheduleMode) -eq 'ClockTime') {
        $candidate = $BaseNow.Date.AddHours($Hour).AddMinutes($Minute)
        if ($candidate -le $BaseNow) {
            $candidate = $candidate.AddDays(1)
        }
        return $candidate
    }

    return $BaseNow.AddHours($Hour).AddMinutes($Minute)
}

function Request-MainWindowShow {
    try {
        [void][MealStickyForm]::AllowSetForegroundWindow(-1)
        Initialize-AppStorage
        Set-Content -LiteralPath $script:ShowRequestPath -Value ([datetime]::Now.ToString('o')) -Encoding UTF8
    }
    catch {
        Write-AppLog -Event 'ShowRequestFailed' -Message $_.Exception.Message -Level 'WARN'
    }
}

function Initialize-ShowRequestState {
    # A second launch may arrive before the first window finishes loading.
    # Leave that request for the timer to process instead of treating it as already handled.
    $script:LastShowRequest = ''
    try {
        $file = Get-Item -LiteralPath $script:ShowRequestPath -ErrorAction Stop
        if ($file.LastWriteTimeUtc -lt [System.Diagnostics.Process]::GetCurrentProcess().StartTime.ToUniversalTime()) {
            $script:LastShowRequest = (Get-Content -LiteralPath $script:ShowRequestPath -Raw -Encoding UTF8).Trim()
        }
    } catch { }
}

function Check-MainWindowShowRequest {
    if (-not (Test-Path -LiteralPath $script:ShowRequestPath -PathType Leaf)) {
        return
    }

    try {
        $request = (Get-Content -LiteralPath $script:ShowRequestPath -Raw -Encoding UTF8).Trim()
        Remove-Item -LiteralPath $script:ShowRequestPath -Force -ErrorAction SilentlyContinue
    }
    catch {
        return
    }

    if ([string]::IsNullOrWhiteSpace($request) -or $request -eq $script:LastShowRequest) {
        return
    }

    $script:LastShowRequest = $request
    Write-AppLog -Event 'ShowRequestReceived' -Message '重复启动请求显示主界面'
    Show-MainWindow
}

function Initialize-SingleInstance {
    $createdNew = $false
    $mutexName = 'Local\meal-reminder-single-instance'
    $mutex = New-Object System.Threading.Mutex($true, $mutexName, [ref]$createdNew)
    if (-not $createdNew) {
        $mutex.Dispose()
        return $false
    }

    $script:SingleInstanceMutex = $mutex
    return $true
}

function Release-SingleInstance {
    if ($null -eq $script:SingleInstanceMutex) {
        return
    }

    try {
        [void]$script:SingleInstanceMutex.ReleaseMutex()
    }
    catch {
    }
    finally {
        $script:SingleInstanceMutex.Dispose()
        $script:SingleInstanceMutex = $null
    }
}

function Get-ModeLabel {
    if ($script:Config.Mode -eq 'Trip') {
        return '出差中'
    }
    return '公司上班'
}

function Get-SingleReminderText {
    $single = $script:Config.SingleReminder
    if (-not $single.Enabled -or [string]::IsNullOrWhiteSpace($single.At)) {
        return '未设置'
    }

    $when = ConvertTo-SingleReminderDateTime -At $single.At -BaseNow ([datetime]::Now)
    if ($null -eq $when) {
        return '未设置'
    }

    if ($single.Triggered) {
        return ('已完成，时间：{0}' -f (Format-SingleReminderDisplay -At $when))
    }

    return ('{0}，状态：等待触发' -f (Format-SingleReminderDisplay -At $when))
}

function Format-SingleReminderDisplay {
    param([datetime]$At)

    $today = [datetime]::Today
    $tomorrow = $today.AddDays(1)
    $dateOnly = $At.Date

    if ($dateOnly -eq $today) {
        return ('今天 {0}' -f $At.ToString('HH:mm'))
    }

    if ($dateOnly -eq $tomorrow) {
        return ('明天 {0}' -f $At.ToString('HH:mm'))
    }

    return $At.ToString('yyyy-MM-dd HH:mm')
}

function Format-ReminderTime {
    param(
        [int]$Hour,
        [int]$Minute
    )

    return ('{0:D2}:{1:D2}' -f $Hour, $Minute)
}

function Get-DailyReminderLabel {
    param([string]$Name)

    switch ($Name) {
        'Lunch' { return '午饭' }
        'Dinner' { return '晚饭' }
        'Overtime' { return '加班结束' }
        default { return $Name }
    }
}

function Get-DailyReminderMessage {
    param(
        [string]$Name,
        [string]$TimeText,
        [string]$MessageMode = 'Default',
        [string]$CustomMessage = ''
    )

    switch ($MessageMode) {
        'Custom' {
            if (-not [string]::IsNullOrWhiteSpace($CustomMessage)) {
                return $CustomMessage.Trim()
            }
            break
        }
        'Random' {
            return (Get-DailyReminderRandomMessage -Name $Name -TimeText $TimeText)
        }
    }

    switch ($Name) {
        'Lunch' { return ('中午 {0} 到啦，先去吃饭。' -f $TimeText) }
        'Dinner' { return ('下午 {0} 到啦，去吃晚饭。' -f $TimeText) }
        'Overtime' { return ('晚上 {0} 到啦，今天可以收工了。' -f $TimeText) }
        default { return ('{0} 到啦。' -f $TimeText) }
    }
}

function Get-DailyReminderRandomMessagePool {
    param([string]$Name)

    return @(
        '饭点已到，打工人开始补充燃料。'
        '别卷了，饭先卷进嘴里。'
        '工位可以晚点回，饭不能晚点吃。'
        '你的胃发来紧急工单：请立即处理。'
        '现在不去，电梯和饭堂都会背叛你。'
        '饭点不是提醒，是撤退信号。'
        '再不出发，排队的人会比 Bug 还多。'
        '打工可以延迟，干饭不能超时。'
        '你的 CPU 过热，请摄入碳水降温。'
        '检测到血糖下降，建议立即启动干饭流程。'
        '电梯窗口期已开启，立即出击。'
        '再慢三分钟，你将加入电梯长征队。'
        '当前适合抢电梯，错过请等下一波人潮。'
        '电梯还没爆满，现在是最佳撤离时间。'
        '快走，电梯容量正在被同事占领。'
        '干饭路线规划完成，请立即前往电梯口。'
        '温馨提示：电梯不会等你，饭也不会。'
        '当前人流量较低，建议马上偷跑。'
        '抢电梯黄金时间已到，冲！'
        '再犹豫，电梯就要进入地狱模式了。'
        '小肚子咕咕叫啦，该去吃饭啦。'
        '今天也要好好吃饭呀。'
        '饭饭时间到，先照顾一下自己吧。'
        '小狗提醒你：该干饭啦，汪！'
        '不管上午多累，饭要认真吃。'
        '你的能量条快空了，请补充饭饭。'
        '叮咚，今日份快乐饭点已送达。'
        '先吃饭，剩下的烦恼等会儿再说。'
        '胃胃说它想见见米饭。'
        '乖，去吃饭，别饿着自己。'
        '汪汪提醒：不吃饭会变笨一点点。'
        '两只小狗一致认为：现在必须吃饭。'
        '小狗雷达检测到饭香，请立即出发。'
        '小饭碗已经准备好啦，快去吃饭。'
        '小狗拍了拍你：别工作了，吃饭去。'
        '今日任务：吃饭、回血、继续做人。'
        '小狗说：饭可以治愈 80% 的上班怨气。'
        '食堂刷新时间已到，请立刻前往。'
        '餐厅即将进入排队副本，请提前进场。'
        '今日干饭副本已开启，建议组队前往。'
        '距离热门菜售罄还有未知时间，快冲。'
        '饭堂 NPC 已上线，请前往领取午餐。'
        '再晚一点，好菜就变成传说了。'
        '当前适合打饭，不适合犹豫。'
        '食堂窗口已开放，干饭人请集合。'
        '前方发现饭菜资源，建议立即采集。'
        '饭点战斗开始，请带上饭卡和尊严。'
        '该暂停一下啦，先去吃饭吧。'
        '忙了一上午，去吃点东西补补能量。'
        '工作先放一放，身体更重要。'
        '饭点到了，别让自己饿太久。'
        '先好好吃饭，下午才有力气继续。'
        '给自己一点休息时间吧。'
        '今天也辛苦了，去吃饭吧。'
        '该让大脑和胃都休息一下了。'
        '吃饭不是偷懒，是续航。'
        '请暂时退出工作模式，进入吃饭模式。'
        '系统检测到饭点：建议立即离开工位。'
        '当前状态：饥饿值上升，工作效率下降。'
        '提醒任务触发：请前往餐厅。'
        '干饭进程已启动，请勿取消。'
        '警告：继续工作可能导致怨气积累。'
        '低电量模式已开启，请摄入午餐。'
        '饭点事件已触发，等待用户响应。'
        '检测到你正在硬撑，系统建议吃饭。'
        '当前最佳策略：保存工作，立即干饭。'
        '请注意，胃部服务正在请求响应。'
        '别装忙了，饭点到了。'
        '你可以不优秀，但不能不吃饭。'
        '再不去吃饭，下午只剩灵魂在上班。'
        '代码不会跑，但饭会被别人打完。'
        '老板可以画饼，你得吃真饭。'
        '你的工位不差你这几分钟，食堂差。'
        '别和工作培养感情了，先和米饭培养。'
        '你不是机器，机器还得充电呢。'
        '别硬扛了，午饭不是可选项。'
        '再不吃饭，你就要开始恨全世界了。'
        '晚饭时间到，今日打工进度暂停。'
        '可以下班干饭了，灵魂请求归位。'
        '今天的疲惫，先交给晚饭处理。'
        '夕阳下班，打工人吃饭。'
        '晚饭是今天最后的温柔补丁。'
        '别让晚饭等太久，它会伤心。'
        '今日份续命晚餐已到点。'
        '打工结束前，先把胃安顿好。'
        '夜晚模式启动，请先吃饭。'
        '今天也活下来了，吃顿好的吧。'
        '今日宜干饭，忌空腹硬撑。'
        '前方高能：饭来了。'
        '别问，问就是该吃饭了。'
        '饭点到了，所有烦恼暂停营业。'
        '吃饭去吧，世界不会因为你离开工位十分钟而崩塌。'
        '胃：我已经忍你很久了。'
        '现在出发，还能假装自己很从容。'
        '干饭不积极，思想有问题。'
        '饭点到了，速速归队。'
        '保存当前工作，加载今日饭菜。'
    )
}

function Get-DailyReminderRandomMessage {
    param(
        [string]$Name,
        [string]$TimeText
    )

    $pool = @(Get-DailyReminderRandomMessagePool -Name $Name)
    if ($pool.Count -eq 0) {
        return (Get-DailyReminderMessage -Name $Name -TimeText $TimeText -MessageMode 'Default')
    }

    # 获取已使用的消息索引
    $item = $script:Config.DailyReminders.$Name
    $usedIndices = @()
    if ($item.PSObject.Properties.Name -contains 'UsedRandomMessages') {
        $usedIndices = @($item.UsedRandomMessages)
    }

    # 清理无效的索引（大于等于池大小的索引）
    $usedIndices = @($usedIndices | Where-Object { $_ -ge 0 -and $_ -lt $pool.Count })

    # 过滤掉已使用的消息
    $availableIndices = @()
    for ($i = 0; $i -lt $pool.Count; $i++) {
        if ($i -notin $usedIndices) {
            $availableIndices += $i
        }
    }

    # 如果所有消息都用完了，重置并从头开始
    if ($availableIndices.Count -eq 0) {
        $availableIndices = @()
        for ($i = 0; $i -lt $pool.Count; $i++) {
            $availableIndices += $i
        }
        $usedIndices = @()
    }

    # 随机选择一个（使用 GUID 哈希作为种子，避免快速连续调用产生相同结果）
    $md5 = [System.Security.Cryptography.MD5]::Create()
    try {
        $hashBytes = $md5.ComputeHash([System.Text.Encoding]::UTF8.GetBytes([guid]::NewGuid().ToString()))
        $seed = [System.BitConverter]::ToInt32($hashBytes, 0)
    }
    finally {
        $md5.Dispose()
    }
    $random = New-Object System.Random($seed)
    $selectedIndex = $availableIndices[$random.Next(0, $availableIndices.Count)]

    # 记录已使用
    $usedIndices += $selectedIndex
    $item.UsedRandomMessages = $usedIndices

    # 保存配置（不在这里保存，由调用方决定何时保存，避免频繁写入）
    # Save-Config

    return $pool[$selectedIndex]
}

function Get-DailyReminderTimeParts {
    param(
        [string]$TimeText,
        [int]$DefaultHour,
        [int]$DefaultMinute
    )

    try {
        $time = Get-TimeOfDay -Value $TimeText
        return [pscustomobject]@{
            Hour = [int]$time.Hours
            Minute = [int]$time.Minutes
        }
    }
    catch {
        return [pscustomobject]@{
            Hour = $DefaultHour
            Minute = $DefaultMinute
        }
    }
}

function Set-DailyReminderSettings {
    param(
        [string]$Name,
        [bool]$Enabled,
        [string]$TimeText
    )

    $item = $script:Config.DailyReminders.$Name
    $changed = ([bool]$item.Enabled -ne $Enabled) -or ([string]$item.Time -ne $TimeText)
    $item.Enabled = $Enabled
    $item.Time = $TimeText
    $messageMode = if ($item.PSObject.Properties.Name -contains 'MessageMode') { [string]$item.MessageMode } else { 'Default' }
    $customMessage = if ($item.PSObject.Properties.Name -contains 'CustomMessage') { [string]$item.CustomMessage } else { '' }
    $item.Message = Get-DailyReminderMessage -Name $Name -TimeText $TimeText -MessageMode $messageMode -CustomMessage $customMessage

    if ($changed) {
        $item.LastFiredDate = $null
    }
}

function Get-DailyReminderMessageSummary {
    param([object]$Item)

    if ($null -eq $Item) {
        return '默认'
    }

    $mode = if ($Item.PSObject.Properties.Name -contains 'MessageMode') { [string]$Item.MessageMode } else { 'Default' }
    switch ($mode) {
        'Custom' {
            $text = if ($Item.PSObject.Properties.Name -contains 'CustomMessage') { [string]$Item.CustomMessage } else { '' }
            if ([string]::IsNullOrWhiteSpace($text)) {
                return '自定义(空)'
            }
            $text = $text.Trim()
            if ($text.Length -gt 8) {
                return ($text.Substring(0, 8) + '...')
            }
            return $text
        }
        'Random' { return '随机' }
        default { return '默认' }
    }
}

function Show-DailyReminderMessageDialog {
    param(
        [System.Windows.Forms.Form]$OwnerForm,
        [string]$Name
    )

    $item = $script:Config.DailyReminders.$Name
    if ($null -eq $item) {
        return
    }

    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = ('{0}消息设置' -f (Get-DailyReminderLabel -Name $Name))
    Set-FormThemeIdentity -Form $dialog -Suffix ('{0}消息设置' -f (Get-DailyReminderLabel -Name $Name))
    $dialog.StartPosition = 'CenterParent'
    $dialog.FormBorderStyle = 'FixedDialog'
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.ShowInTaskbar = $false
    $dialog.BackColor = $script:Colors.Surface
    $dialog.ClientSize = New-Object System.Drawing.Size(480, 312)
    $dialog.Font = New-Object System.Drawing.Font('Segoe UI', 10)

    $title = New-Object System.Windows.Forms.Label
    $title.Text = ('{0}消息' -f (Get-DailyReminderLabel -Name $Name))
    $title.AutoSize = $true
    $title.Location = New-Object System.Drawing.Point(24, 22)
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
    $title.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($title)

    $modeLabel = New-Object System.Windows.Forms.Label
    $modeLabel.Text = '消息模式'
    $modeLabel.AutoSize = $true
    $modeLabel.Location = New-Object System.Drawing.Point(26, 68)
    $modeLabel.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($modeLabel)

    $modeBox = New-Object System.Windows.Forms.ComboBox
    $modeBox.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
    $modeBox.Location = New-Object System.Drawing.Point(108, 64)
    $modeBox.Size = New-Object System.Drawing.Size(150, 30)
    [void]$modeBox.Items.Add('默认消息')
    [void]$modeBox.Items.Add('自定义消息')
    [void]$modeBox.Items.Add('随机消息')
    $mode = if ($item.PSObject.Properties.Name -contains 'MessageMode') { [string]$item.MessageMode } else { 'Default' }
    $modeBox.SelectedIndex = switch ($mode) {
        'Custom' { 1 }
        'Random' { 2 }
        default { 0 }
    }
    $dialog.Controls.Add($modeBox)

    $summaryLabel = New-Object System.Windows.Forms.Label
    $summaryLabel.AutoSize = $false
    $summaryLabel.Location = New-Object System.Drawing.Point(276, 67)
    $summaryLabel.Size = New-Object System.Drawing.Size(180, 24)
    $summaryLabel.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($summaryLabel)

    $customLabel = New-Object System.Windows.Forms.Label
    $customLabel.Text = '自定义内容'
    $customLabel.AutoSize = $true
    $customLabel.Location = New-Object System.Drawing.Point(26, 108)
    $customLabel.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($customLabel)

    $customBox = New-Object System.Windows.Forms.TextBox
    $customBox.Location = New-Object System.Drawing.Point(108, 104)
    $customBox.Size = New-Object System.Drawing.Size(348, 26)
    $customBox.Multiline = $true
    $customBox.ScrollBars = [System.Windows.Forms.ScrollBars]::Vertical
    $customBox.Text = if ($item.PSObject.Properties.Name -contains 'CustomMessage') { [string]$item.CustomMessage } else { '' }
    $customBox.Height = 88
    $dialog.Controls.Add($customBox)

    $previewLabel = New-Object System.Windows.Forms.Label
    $previewLabel.AutoSize = $false
    $previewLabel.Location = New-Object System.Drawing.Point(26, 204)
    $previewLabel.Size = New-Object System.Drawing.Size(430, 48)
    $previewLabel.ForeColor = $script:Colors.Blue
    $dialog.Controls.Add($previewLabel)

    $error = New-Object System.Windows.Forms.Label
    $error.AutoSize = $false
    $error.Location = New-Object System.Drawing.Point(26, 258)
    $error.Size = New-Object System.Drawing.Size(428, 22)
    $error.ForeColor = [System.Drawing.Color]::FromArgb(220, 38, 38)
    $dialog.Controls.Add($error)

    $saveBtn = New-Object AppNoFocusButton
    $saveBtn.Text = '保存'
    $saveBtn.Size = New-Object System.Drawing.Size(92, 34)
    $saveBtn.Location = New-Object System.Drawing.Point(252, 276)
    $saveBtn.BackColor = $script:Colors.Blue
    $saveBtn.ForeColor = [System.Drawing.Color]::White
    $saveBtn.FlatStyle = 'Flat'
    $saveBtn.FlatAppearance.BorderSize = 0
    $dialog.Controls.Add($saveBtn)

    $cancelBtn = New-Object AppNoFocusButton
    $cancelBtn.Text = '取消'
    $cancelBtn.Size = New-Object System.Drawing.Size(92, 34)
    $cancelBtn.Location = New-Object System.Drawing.Point(352, 276)
    $cancelBtn.BackColor = $script:Colors.Surface
    $cancelBtn.ForeColor = $script:Colors.Text
    $cancelBtn.FlatStyle = 'Flat'
    $cancelBtn.FlatAppearance.BorderColor = $script:Colors.Border
    $cancelBtn.FlatAppearance.BorderSize = 1
    $dialog.Controls.Add($cancelBtn)

    $updatePreview = {
        $selectedMode = switch ($modeBox.SelectedIndex) {
            1 { 'Custom' }
            2 { 'Random' }
            default { 'Default' }
        }
        $customBox.Enabled = ($selectedMode -eq 'Custom')
        $customLabel.ForeColor = if ($customBox.Enabled) { $script:Colors.Text } else { $script:Colors.Muted }
        $tempSummaryItem = [pscustomobject]@{
            MessageMode = $selectedMode
            CustomMessage = $customBox.Text
        }
        $summaryLabel.Text = '当前选择：' + (Get-DailyReminderMessageSummary -Item $tempSummaryItem)
        $previewText = Get-DailyReminderMessage -Name $Name -TimeText ([string]$item.Time) -MessageMode $selectedMode -CustomMessage $customBox.Text
        $previewLabel.Text = ('预览：{0}' -f $previewText)
    }

    $modeBox.Add_SelectedIndexChanged({ & $updatePreview })
    $customBox.Add_TextChanged({ & $updatePreview })

    $saveBtn.Add_Click({
        param($sender, $e)

        $selectedMode = switch ($modeBox.SelectedIndex) {
            1 { 'Custom' }
            2 { 'Random' }
            default { 'Default' }
        }
        $customText = $customBox.Text.Trim()
        if ($selectedMode -eq 'Custom' -and [string]::IsNullOrWhiteSpace($customText)) {
            $error.Text = '自定义消息不能为空。'
            return
        }

        $item.MessageMode = $selectedMode
        $item.CustomMessage = if ($selectedMode -eq 'Custom') { $customText } else { '' }
        $item.Message = Get-DailyReminderMessage -Name $Name -TimeText ([string]$item.Time) -MessageMode $selectedMode -CustomMessage $item.CustomMessage
        Save-Config
        Update-MainStatus
        Update-DailyReminderRows
        Write-AppLog -Event 'DailyReminderMessageSaved' -Message ('{0} 消息模式={1}' -f (Get-DailyReminderLabel -Name $Name), $selectedMode)
        Show-Toast -Message ('{0}消息已保存' -f (Get-DailyReminderLabel -Name $Name)) -Accent $script:Colors.Green
        $dialog.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dialog.Close()
    })

    $cancelBtn.Add_Click({
        param($sender, $e)
        $dialog.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $dialog.Close()
    })

    $dialog.Add_Shown({
        param($sender, $e)
        Enable-WindowGlass -Form $sender
        Start-FormFadeIn -Form $sender -TargetOpacity 0.98
        & $updatePreview
    })

    [void]$dialog.ShowDialog($OwnerForm)
}

function Get-NextDailyText {
    $result = New-Object System.Collections.Generic.List[string]
    $snoozeUntil = Get-SnoozeUntil
    foreach ($name in 'Lunch', 'Dinner', 'Overtime') {
        $item = $script:Config.DailyReminders.$name
        $state = if ($script:Config.Mode -eq 'Trip') {
            '出差屏蔽'
        }
        elseif (-not $item.Enabled) {
            '单独屏蔽'
        }
        elseif ((Test-SnoozeActive) -and $script:Config.SnoozeReminder.KeyName -eq $name) {
            '贪睡到 {0:HH:mm}' -f $snoozeUntil
        }
        elseif ($item.LastFiredDate -eq (Get-Date).ToString('yyyy-MM-dd')) {
            '今日已提醒'
        }
        else {
            '待提醒'
        }
        $result.Add(('{0} {1} ({2})' -f (Get-DailyReminderLabel -Name $name), $item.Time, $state))
    }
    return ($result -join '  |  ')
}

function Get-DailyReminderStateText {
    param([string]$Name)

    $item = $script:Config.DailyReminders.$Name
    $todayText = (Get-Date).ToString('yyyy-MM-dd')
    if ($script:Config.Mode -eq 'Trip') {
        if ($item.Enabled) {
            return '出差中，暂不提醒'
        }
        return '出差中，且已单独屏蔽'
    }

    if (-not $item.Enabled) {
        return '已单独屏蔽'
    }

    if ((Test-SnoozeActive) -and $script:Config.SnoozeReminder.KeyName -eq $Name) {
        return ('贪睡中，{0:HH:mm} 再提醒' -f (Get-SnoozeUntil))
    }

    if ($item.LastFiredDate -eq $todayText) {
        return '今日已提醒'
    }

    try {
        if ([datetime]::Now -ge (Get-ScheduledDateTime -TimeText $item.Time)) {
            return '今日已过时间'
        }
    }
    catch {
    }

    return '提醒已开启'
}

function Test-DailyReminderToggleVisible {
    param([string]$Name)

    $item = $script:Config.DailyReminders.$Name
    $todayText = (Get-Date).ToString('yyyy-MM-dd')
    if ($item.LastFiredDate -eq $todayText) {
        return $false
    }

    try {
        if ([datetime]::Now -ge (Get-ScheduledDateTime -TimeText $item.Time)) {
            return $false
        }
    }
    catch {
        return $true
    }

    return $true
}

function Update-DailyReminderRows {
    if ($null -eq $script:DailyReminderRows) {
        return
    }

    foreach ($name in 'Lunch', 'Dinner', 'Overtime') {
        if (-not $script:DailyReminderRows.ContainsKey($name)) {
            continue
        }

        $row = $script:DailyReminderRows[$name]
        $item = $script:Config.DailyReminders.$name
        $isEnabled = [bool]$item.Enabled
        $toggleVisible = Test-DailyReminderToggleVisible -Name $name
        $row.TimeLabel.Text = ('{0}  {1}' -f (Get-DailyReminderLabel -Name $name), $item.Time)
        $row.StateLabel.Text = Get-DailyReminderStateText -Name $name
        $row.ToggleButton.Text = if ($isEnabled) { '屏蔽' } else { '开启' }
        $row.ToggleButton.Visible = $toggleVisible

        if ($script:Config.Mode -eq 'Trip' -or ((Test-SnoozeActive) -and $script:Config.SnoozeReminder.KeyName -eq $name)) {
            $row.StateLabel.ForeColor = $script:Colors.Orange
        }
        elseif (-not $toggleVisible -and $isEnabled) {
            $row.StateLabel.ForeColor = $script:Colors.Muted
        }
        elseif ($isEnabled) {
            $row.StateLabel.ForeColor = $script:Colors.Green
        }
        else {
            $row.StateLabel.ForeColor = $script:Colors.Muted
        }

        $toggleBack = Blend-Color -From $script:Colors.Surface -To $script:Colors.Background -Amount 0.25
        $toggleHover = Blend-Color -From $toggleBack -To $script:Colors.Border -Amount 0.55
        $togglePress = Blend-Color -From $toggleBack -To $script:Colors.Border -Amount 0.82
        if ($isEnabled) {
            Set-AnimatedButtonStyle -Button $row.ToggleButton `
                -BaseBack $toggleBack `
                -BaseFore $script:Colors.Orange `
                -HoverBack $toggleHover `
                -PressBack $togglePress `
                -BorderColor $script:Colors.Border
        }
        else {
            Set-AnimatedButtonStyle -Button $row.ToggleButton `
                -BaseBack $toggleBack `
                -BaseFore $script:Colors.Green `
                -HoverBack $toggleHover `
                -PressBack $togglePress `
                -BorderColor $script:Colors.Border
        }
    }
}

function Toggle-DailyReminderBlock {
    param([string]$Name)

    if (-not (Test-DailyReminderToggleVisible -Name $Name)) {
        Show-Toast -Message ('{0}已经过了今天的操作时间' -f (Get-DailyReminderLabel -Name $Name)) -Accent $script:Colors.Muted
        Update-DailyReminderRows
        return
    }

    $item = $script:Config.DailyReminders.$Name
    $item.Enabled = -not [bool]$item.Enabled
    Save-Config
    Update-MainStatus

    $action = if ($item.Enabled) { '已开启' } else { '已屏蔽' }
    $accent = if ($item.Enabled) { $script:Colors.Green } else { $script:Colors.Orange }
    Write-AppLog -Event 'DailyToggle' -Message ('{0} {1}' -f (Get-DailyReminderLabel -Name $Name), $action)
    Show-Toast -Message ('{0}提醒{1}' -f (Get-DailyReminderLabel -Name $Name), $action) -Accent $accent
}

function Get-CustomReminderList {
    if ($null -eq $script:Config -or -not ($script:Config.PSObject.Properties.Name -contains 'CustomReminders') -or $null -eq $script:Config.CustomReminders) {
        return @()
    }

    return @($script:Config.CustomReminders)
}

function New-CustomReminder {
    param(
        [string]$At = $null,
        [string]$TimeText = '09:00',
        [string]$Title = '自定义提醒',
        [string]$Message = '你设置的自定义提醒时间到了。',
        [bool]$Enabled = $true,
        [bool]$Strong = $false,
        [bool]$Sound = $false,
        [int]$RepeatMinutes = 0
    )

    $atText = $null
    if (-not [string]::IsNullOrWhiteSpace($At)) {
        $atValue = Ensure-DateTime $At
        if ($null -ne $atValue) {
            $atText = $atValue.ToString('o')
            $TimeText = $atValue.ToString('HH:mm')
        }
    }

    return [pscustomobject]@{
        Id = [guid]::NewGuid().ToString('N')
        Enabled = $Enabled
        At = $atText
        Time = $TimeText
        Title = $Title
        Message = $Message
        LastFiredDate = $null
        Strong = $Strong
        Sound = $Sound
        RepeatMinutes = [Math]::Max(0, $RepeatMinutes)
    }
}

function Get-CustomReminderRepeatMinutes {
    param([object]$Item)

    if ($null -eq $Item -or -not ($Item.PSObject.Properties.Name -contains 'RepeatMinutes')) {
        return 0
    }

    try {
        return [Math]::Max(0, [int]$Item.RepeatMinutes)
    }
    catch {
        return 0
    }
}

function Get-CustomReminderAtDateTime {
    param([object]$Item)

    if ($null -eq $Item) {
        return $null
    }

    if ($Item.PSObject.Properties.Name -contains 'At' -and -not [string]::IsNullOrWhiteSpace([string]$Item.At)) {
        return Ensure-DateTime $Item.At
    }

    return $null
}

function Get-CustomReminderDueAt {
    param([object]$Item)

    $at = Get-CustomReminderAtDateTime -Item $Item
    if ($null -ne $at) {
        return $at
    }

    if ($null -eq $Item -or -not ($Item.PSObject.Properties.Name -contains 'Time')) {
        return $null
    }

    try {
        return Get-ScheduledDateTime -TimeText ([string]$Item.Time)
    }
    catch {
        return $null
    }
}

function Format-CustomReminderAtText {
    param([datetime]$At)

    if ($At.Date -eq [datetime]::Today.Date) {
        return ('今天 {0}' -f $At.ToString('HH:mm'))
    }

    return $At.ToString('yyyy-MM-dd HH:mm')
}

function Get-CustomReminderDisplayText {
    param([object]$Item)

    if ($null -eq $Item) {
        return ''
    }

    $state = if (-not [bool]$Item.Enabled) {
        '已关闭'
    }
    elseif ($script:Config.Mode -eq 'Trip') {
        '出差屏蔽'
    }
    elseif ($Item.LastFiredDate -eq (Get-Date).ToString('yyyy-MM-dd')) {
        '今日已提醒'
    }
    else {
        '待提醒'
    }

    $dueAt = Get-CustomReminderDueAt -Item $Item
    $repeatMinutes = Get-CustomReminderRepeatMinutes -Item $Item
    $timeText = if ($null -ne $dueAt -and (Get-CustomReminderAtDateTime -Item $Item)) {
        Format-CustomReminderAtText -At $dueAt
    }
    elseif ($Item.PSObject.Properties.Name -contains 'Time') {
        [string]$Item.Time
    }
    else {
        ''
    }

    $repeatText = if ($repeatMinutes -gt 0) { '  循环{0}分钟' -f $repeatMinutes } else { '' }
    return ('{0}  {1}{2}  [{3}]' -f $timeText, $Item.Title, $repeatText, $state)
}

function Get-NextCustomText {
    $items = Get-CustomReminderList | Where-Object { [bool]$_.Enabled }
    if (-not $items -or @($items).Count -eq 0) {
        return '自定义：未设置'
    }

    $enabledCount = @($items).Count
    $nextItems = @(
        $items |
            ForEach-Object {
                [pscustomobject]@{
                    Item = $_
                    DueAt = Get-CustomReminderDueAt -Item $_
                    HasAt = [bool](Get-CustomReminderAtDateTime -Item $_)
                }
            } |
            Where-Object { $null -ne $_.DueAt } |
            Sort-Object DueAt |
            Select-Object -First 2 |
            ForEach-Object {
                $displayTime = if ($_.HasAt) {
                    Format-CustomReminderAtText -At $_.DueAt
                }
                else {
                    [string]$_.Item.Time
                }
                '{0} {1}' -f $displayTime, $_.Item.Title
            }
    )
    return ('自定义：{0}个开启，最近 {1}' -f $enabledCount, ($nextItems -join '、'))
}

function Format-ReminderRemaining {
    param(
        [datetime]$DueAt,
        [datetime]$Now = ([datetime]::Now)
    )

    $span = $DueAt - $Now
    if ($span.TotalSeconds -le 0) {
        return '现在'
    }

    $days = [int][Math]::Floor($span.TotalDays)
    $hours = $span.Hours
    $minutes = [Math]::Max(0, [int][Math]::Ceiling($span.Minutes + ($span.Seconds / 60.0)))
    if ($minutes -ge 60) {
        $hours++
        $minutes = 0
    }

    if ($days -gt 0) {
        return ('{0}天{1}小时' -f $days, $hours)
    }
    if ($hours -gt 0) {
        return ('{0}小时{1}分钟' -f $hours, $minutes)
    }
    return ('{0}分钟' -f $minutes)
}

function Get-NextReminderInfo {
    param([datetime]$Now = ([datetime]::Now))

    if ($null -eq $script:Config) {
        return '下一个：配置未加载'
    }

    if ($script:Config.Mode -eq 'Trip') {
        return '下一个：出差中，全部提醒已暂停'
    }

    if (Test-TodayPauseActive) {
        return '下一个：今日已暂停'
    }

    $candidates = New-Object System.Collections.Generic.List[object]

    if (Test-SnoozeActive -Now $Now) {
        $until = Get-SnoozeUntil
        if ($null -ne $until) {
            $title = if ([string]::IsNullOrWhiteSpace([string]$script:Config.SnoozeReminder.Title)) { '贪睡提醒' } else { [string]$script:Config.SnoozeReminder.Title }
            $candidates.Add([pscustomobject]@{ Title = $title; DueAt = $until })
        }
    }

    foreach ($name in 'Lunch', 'Dinner', 'Overtime') {
        $item = $script:Config.DailyReminders.$name
        if (-not [bool]$item.Enabled) {
            continue
        }

        for ($offset = 0; $offset -le 14; $offset++) {
            $date = $Now.Date.AddDays($offset)
            if (-not (Test-WorkDate -Date $date)) {
                continue
            }

            if ($offset -eq 0 -and $item.LastFiredDate -eq $Now.ToString('yyyy-MM-dd')) {
                continue
            }

            try {
                $dueAt = $date.Add((Get-TimeOfDay -Value ([string]$item.Time)))
            }
            catch {
                break
            }

            if ($dueAt -gt $Now) {
                $candidates.Add([pscustomobject]@{ Title = (Get-DailyReminderLabel -Name $name); DueAt = $dueAt })
                break
            }
        }
    }

    foreach ($item in (Get-CustomReminderList)) {
        if (-not [bool]$item.Enabled) {
            continue
        }

        $dueAt = Get-CustomReminderDueAt -Item $item
        if ($null -eq $dueAt) {
            continue
        }

        if ($null -ne (Get-CustomReminderAtDateTime -Item $item)) {
            if ($dueAt -le $Now -or $item.LastFiredDate -eq $dueAt.ToString('yyyy-MM-dd')) {
                continue
            }
        }
        else {
            if ($dueAt -le $Now -or $item.LastFiredDate -eq $Now.ToString('yyyy-MM-dd')) {
                $dueAt = $dueAt.AddDays(1)
            }
        }

        $candidates.Add([pscustomobject]@{ Title = [string]$item.Title; DueAt = $dueAt })
    }

    $single = $script:Config.SingleReminder
    if ($single.Enabled -and -not $single.Triggered -and -not [string]::IsNullOrWhiteSpace([string]$single.At)) {
        $dueAt = ConvertTo-SingleReminderDateTime -At $single.At -BaseNow $Now
        if ($null -ne $dueAt -and $dueAt -gt $Now) {
            $title = if ([string]::IsNullOrWhiteSpace([string]$single.Label)) { '单次提醒' } else { [string]$single.Label }
            $candidates.Add([pscustomobject]@{ Title = $title; DueAt = $dueAt })
        }
    }

    $next = $candidates | Sort-Object DueAt | Select-Object -First 1
    if ($null -eq $next) {
        return '下一个：暂无待触发提醒'
    }

    return ('下一个：{0} {1}，剩余 {2}' -f $next.Title, $next.DueAt.ToString('HH:mm'), (Format-ReminderRemaining -DueAt $next.DueAt -Now $Now))
}

function Get-MealStats {
    $empty = [pscustomobject]@{
        ThisWeekTotal = 0
        ThisWeekOnTimeCount = 0
        ThisWeekLunchCount = 0
        ThisWeekDinnerCount = 0
        ThisWeekDelayedCount = 0
        ThisWeekSnoozeCount = 0
        ThisWeekNotOnTimeCount = 0
        WeekStart = $null
        WeekEnd = $null
        WorkScheduleText = ''
        OnTimeRate = 0
        DayRows = @()
        OnTimeDates = @()
        NotOnTimeDates = @()
        DelayedDates = @()
        DisplayString = ''
    }

    $today = [datetime]::Today
    $monday = Get-WeekMonday -Date $today
    $sunday = $monday.AddDays(6)
    $empty.WeekStart = $monday
    $empty.WeekEnd = $sunday
    $empty.WorkScheduleText = Get-WorkScheduleText

    $workDates = New-Object 'System.Collections.Generic.HashSet[string]'
    $cursor = $monday
    while ($cursor -le $today) {
        if (Test-WorkDate -Date $cursor) {
            [void]$workDates.Add($cursor.ToString('yyyy-MM-dd'))
        }
        $cursor = $cursor.AddDays(1)
    }

    if (-not (Test-Path -LiteralPath $script:StatsPath -PathType Leaf)) {
        $empty.ThisWeekTotal = $workDates.Count
        return $empty
    }

    try {
        $logText = Read-Utf8Text -Path $script:StatsPath
    }
    catch {
        $empty.ThisWeekTotal = $workDates.Count
        return $empty
    }

    if ([string]::IsNullOrWhiteSpace($logText)) {
        $empty.ThisWeekTotal = $workDates.Count
        return $empty
    }

    $lunchDates = New-Object 'System.Collections.Generic.HashSet[string]'
    $dinnerDates = New-Object 'System.Collections.Generic.HashSet[string]'
    $delayedDates = New-Object 'System.Collections.Generic.HashSet[string]'
    $recordDates = New-Object 'System.Collections.Generic.HashSet[string]'
    $snoozeCount = 0
    $dailyPattern = '^(\d{4}-\d{2}-\d{2})\s+\d{2}:\d{2}:\d{2}\s+\[INFO\]\s+DailyFired\s+-\s+(午饭|晚饭)\s+'
    $snoozeKeyPattern = '^(\d{4}-\d{2}-\d{2})\s+\d{2}:\d{2}:\d{2}\s+\[INFO\]\s+SnoozeSet\s+-\s+.*Key=(Lunch|Dinner)(\s|\||$)'
    $snoozeLegacyPattern = '^(\d{4}-\d{2}-\d{2})\s+\d{2}:\d{2}:\d{2}\s+\[INFO\]\s+SnoozeSet\s+-\s+(?!.*Key=).*(午饭|晚饭)'

    foreach ($line in ($logText -split "\r\n|\n|\r")) {
        if ($line -match $dailyPattern) {
            try {
                $logDate = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
            }
            catch {
                continue
            }

            if ($logDate -lt $monday -or $logDate -gt $sunday -or -not $workDates.Contains($Matches[1])) {
                continue
            }

            [void]$recordDates.Add($Matches[1])
            if ($Matches[2] -eq '午饭') {
                [void]$lunchDates.Add($Matches[1])
            }
            elseif ($Matches[2] -eq '晚饭') {
                [void]$dinnerDates.Add($Matches[1])
            }
        }
        elseif (($line -match $snoozeKeyPattern) -or ($line -match $snoozeLegacyPattern)) {
            try {
                $logDate = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
            }
            catch {
                continue
            }

            if ($logDate -lt $monday -or $logDate -gt $sunday -or -not $workDates.Contains($Matches[1])) {
                continue
            }

            [void]$recordDates.Add($Matches[1])
            [void]$delayedDates.Add($Matches[1])
            $snoozeCount++
        }
    }

    $eligibleDates = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($dateText in $workDates) {
        try {
            $dateValue = [datetime]::ParseExact($dateText, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
        }
        catch {
            continue
        }

        if ($dateValue -lt $today -or $recordDates.Contains($dateText)) {
            [void]$eligibleDates.Add($dateText)
        }
    }

    $onTimeDates = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($date in $lunchDates) { [void]$onTimeDates.Add($date) }
    foreach ($date in $dinnerDates) { [void]$onTimeDates.Add($date) }
    foreach ($date in @($onTimeDates)) {
        if (-not $eligibleDates.Contains($date) -or $delayedDates.Contains($date)) {
            [void]$onTimeDates.Remove($date)
        }
    }

    $notOnTimeDates = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($dateText in $eligibleDates) {
        if (-not $onTimeDates.Contains($dateText)) {
            [void]$notOnTimeDates.Add($dateText)
        }
    }

    $dayRows = @()
    foreach ($dateText in @($workDates | Sort-Object)) {
        try {
            $dateValue = [datetime]::ParseExact($dateText, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
        }
        catch {
            continue
        }

        $hasLunch = $lunchDates.Contains($dateText)
        $hasDinner = $dinnerDates.Contains($dateText)
        $hasDelay = $delayedDates.Contains($dateText)
        $isEligible = $eligibleDates.Contains($dateText)
        $status = if (-not $isEligible) {
            '今日未记录'
        }
        elseif ($onTimeDates.Contains($dateText)) {
            '准点'
        }
        elseif ($hasDelay) {
            '不准点（推延）'
        }
        else {
            '不准点'
        }

        $dayRows += [pscustomobject]@{
            Date = $dateValue
            DateText = $dateText
            Weekday = $dateValue.ToString('dddd')
            Lunch = $hasLunch
            Dinner = $hasDinner
            Delayed = $hasDelay
            Eligible = $isEligible
            Status = $status
        }
    }

    $notOnTimeCount = [Math]::Max(0, $eligibleDates.Count - $onTimeDates.Count)
    $onTimeRate = if ($eligibleDates.Count -gt 0) { [Math]::Round(($onTimeDates.Count * 100.0) / $eligibleDates.Count, 1) } else { 0 }
    $display = ''
    if ($eligibleDates.Count -gt 0) {
        $display = ('本周准点吃饭 {0}/{1} 天，不准点 {2} 天' -f $onTimeDates.Count, $eligibleDates.Count, $notOnTimeCount)
    }

    return [pscustomobject]@{
        ThisWeekTotal = $eligibleDates.Count
        ThisWeekOnTimeCount = $onTimeDates.Count
        ThisWeekLunchCount = $lunchDates.Count
        ThisWeekDinnerCount = $dinnerDates.Count
        ThisWeekDelayedCount = $delayedDates.Count
        ThisWeekSnoozeCount = $snoozeCount
        ThisWeekNotOnTimeCount = $notOnTimeCount
        WeekStart = $monday
        WeekEnd = $sunday
        WorkScheduleText = Get-WorkScheduleText
        OnTimeRate = $onTimeRate
        DayRows = $dayRows
        OnTimeDates = @($onTimeDates | Sort-Object)
        NotOnTimeDates = @($notOnTimeDates | Sort-Object)
        DelayedDates = @($delayedDates | Sort-Object)
        DisplayString = $display
    }
}

function Update-TrayStats {
    if ($null -eq $script:TrayIcon) {
        return
    }

    $baseText = Get-ThemeWindowTitle -Theme $script:Config.Preferences.Theme
    if ($script:TrayNextReminderItem) {
        $script:TrayNextReminderItem.Text = Get-NextReminderInfo
    }

    $stats = Get-MealStats
    if ([string]::IsNullOrWhiteSpace($stats.DisplayString)) {
        $script:TrayIcon.Text = $baseText
        return
    }

    $text = ('{0} | {1}' -f $baseText, $stats.DisplayString)
    if ($text.Length -gt 63) {
        $text = $text.Substring(0, 63)
    }
    $script:TrayIcon.Text = $text
}

function Start-TrayIconBlink {
    if ($null -eq $script:TrayIcon) {
        return
    }

    # 如果已经在闪烁，先停止
    Stop-TrayIconBlink

    # 保存原始图标
    $script:TrayIconOriginalIcon = $script:TrayIcon.Icon

    # 预创建空白图标（避免每次闪烁都创建新对象）
    $script:TrayIconBlankIcon = New-Object System.Drawing.Icon([System.Drawing.SystemIcons]::Application, 16, 16)

    $script:TrayIconBlinkCount = 0
    $script:TrayIconBlinkTimer = New-Object System.Windows.Forms.Timer
    $script:TrayIconBlinkTimer.Interval = 500
    $script:TrayIconBlinkTimer.Add_Tick({
        param($sender, $e)

        $script:TrayIconBlinkCount++

        # 交替显示图标和透明图标
        if ($script:TrayIconBlinkCount % 2 -eq 1) {
            # 显示空白图标
            if ($null -ne $script:TrayIconBlankIcon) {
                $script:TrayIcon.Icon = $script:TrayIconBlankIcon
            }
        }
        else {
            # 显示原始图标
            if ($null -ne $script:TrayIconOriginalIcon) {
                $script:TrayIcon.Icon = $script:TrayIconOriginalIcon
            }
        }

        # 达到最大闪烁次数后停止
        if ($script:TrayIconBlinkCount -ge $script:TrayIconBlinkMaxCount) {
            Stop-TrayIconBlink
        }
    })
    $script:TrayIconBlinkTimer.Start()
}

function Stop-TrayIconBlink {
    if ($null -ne $script:TrayIconBlinkTimer) {
        $script:TrayIconBlinkTimer.Stop()
        $script:TrayIconBlinkTimer.Dispose()
        $script:TrayIconBlinkTimer = $null
    }

    # 恢复原始图标
    if ($null -ne $script:TrayIcon -and $null -ne $script:TrayIconOriginalIcon) {
        $script:TrayIcon.Icon = $script:TrayIconOriginalIcon
    }

    # 释放空白图标资源
    if ($null -ne $script:TrayIconBlankIcon) {
        $script:TrayIconBlankIcon.Dispose()
        $script:TrayIconBlankIcon = $null
    }

    $script:TrayIconOriginalIcon = $null
    $script:TrayIconBlinkCount = 0
}

function Show-MealStatsDialog {
    param([System.Windows.Forms.Form]$OwnerForm)

    $stats = Get-MealStats
    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = '本周统计'
    Set-FormThemeIdentity -Form $dialog -Suffix '本周统计'
    $dialog.StartPosition = 'CenterParent'
    $dialog.FormBorderStyle = 'FixedDialog'
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.ShowInTaskbar = $false
    $dialog.TopMost = $true
    $dialog.BackColor = $script:Colors.Surface
    $dialog.ClientSize = New-Object System.Drawing.Size(620, 500)
    $dialog.Font = New-Object System.Drawing.Font('Segoe UI', 10)

    $title = New-Object System.Windows.Forms.Label
    $title.Text = '本周吃饭统计'
    $title.AutoSize = $true
    $title.Location = New-Object System.Drawing.Point(24, 24)
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 17, [System.Drawing.FontStyle]::Bold)
    $title.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($title)

    $scope = New-Object System.Windows.Forms.Label
    $scope.AutoSize = $false
    $scope.Location = New-Object System.Drawing.Point(26, 60)
    $scope.Size = New-Object System.Drawing.Size(560, 24)
    $scope.ForeColor = $script:Colors.Muted
    $scope.Text = ('{0:yyyy-MM-dd} 到 {1:yyyy-MM-dd} | {2}' -f $stats.WeekStart, $stats.WeekEnd, $stats.WorkScheduleText)
    $dialog.Controls.Add($scope)

    $addMetric = {
        param(
            [string]$Caption,
            [string]$Value,
            [int]$Left,
            [int]$Top,
            [System.Drawing.Color]$Accent
        )

        $panel = New-Object System.Windows.Forms.Panel
        $panel.Location = New-Object System.Drawing.Point($Left, $Top)
        $panel.Size = New-Object System.Drawing.Size(132, 74)
        $panel.BackColor = Blend-Color -From $script:Colors.Surface -To $script:Colors.Background -Amount 0.25
        $panel.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
        $dialog.Controls.Add($panel)

        $valueLabel = New-Object System.Windows.Forms.Label
        $valueLabel.AutoSize = $false
        $valueLabel.Location = New-Object System.Drawing.Point(10, 10)
        $valueLabel.Size = New-Object System.Drawing.Size(110, 30)
        $valueLabel.Text = $Value
        $valueLabel.ForeColor = $Accent
        $valueLabel.Font = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold)
        $panel.Controls.Add($valueLabel)

        $captionLabel = New-Object System.Windows.Forms.Label
        $captionLabel.AutoSize = $false
        $captionLabel.Location = New-Object System.Drawing.Point(10, 44)
        $captionLabel.Size = New-Object System.Drawing.Size(110, 20)
        $captionLabel.Text = $Caption
        $captionLabel.ForeColor = $script:Colors.Muted
        $captionLabel.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Regular)
        $panel.Controls.Add($captionLabel)
    }

    & $addMetric -Caption '准点天数' -Value ('{0}/{1}' -f $stats.ThisWeekOnTimeCount, $stats.ThisWeekTotal) -Left 28 -Top 100 -Accent $script:Colors.Green
    & $addMetric -Caption '不准点天数' -Value ([string]$stats.ThisWeekNotOnTimeCount) -Left 174 -Top 100 -Accent $script:Colors.Orange
    & $addMetric -Caption '推延次数' -Value ([string]$stats.ThisWeekSnoozeCount) -Left 320 -Top 100 -Accent $script:Colors.Purple
    & $addMetric -Caption '准点率' -Value ('{0}%' -f $stats.OnTimeRate) -Left 466 -Top 100 -Accent $script:Colors.Blue

    $mealSummary = New-Object System.Windows.Forms.Label
    $mealSummary.AutoSize = $false
    $mealSummary.Location = New-Object System.Drawing.Point(28, 190)
    $mealSummary.Size = New-Object System.Drawing.Size(560, 26)
    $mealSummary.ForeColor = $script:Colors.Text
    $mealSummary.Text = ('午饭记录 {0} 次 | 晚饭记录 {1} 次 | 推延日期 {2} 天' -f $stats.ThisWeekLunchCount, $stats.ThisWeekDinnerCount, $stats.ThisWeekDelayedCount)
    $dialog.Controls.Add($mealSummary)

    $list = New-Object System.Windows.Forms.ListView
    $list.Location = New-Object System.Drawing.Point(28, 226)
    $list.Size = New-Object System.Drawing.Size(560, 200)
    $list.View = [System.Windows.Forms.View]::Details
    $list.FullRowSelect = $true
    $list.GridLines = $false
    $list.HideSelection = $false
    $list.BackColor = $script:Colors.Surface
    $list.ForeColor = $script:Colors.Text
    $list.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    [void]$list.Columns.Add('日期', 105)
    [void]$list.Columns.Add('星期', 95)
    [void]$list.Columns.Add('午饭', 70)
    [void]$list.Columns.Add('晚饭', 70)
    [void]$list.Columns.Add('推延', 70)
    [void]$list.Columns.Add('状态', 130)
    foreach ($row in @($stats.DayRows)) {
        $item = New-Object System.Windows.Forms.ListViewItem($row.DateText)
        [void]$item.SubItems.Add($row.Weekday)
        $lunchText = if ($row.Lunch) { '已记' } else { '-' }
        $dinnerText = if ($row.Dinner) { '已记' } else { '-' }
        $delayedText = if ($row.Delayed) { '有' } else { '-' }
        [void]$item.SubItems.Add($lunchText)
        [void]$item.SubItems.Add($dinnerText)
        [void]$item.SubItems.Add($delayedText)
        [void]$item.SubItems.Add($row.Status)
        if ($row.Status -eq '准点') {
            $item.ForeColor = $script:Colors.Green
        }
        elseif ($row.Status -like '不准点*') {
            $item.ForeColor = $script:Colors.Orange
        }
        else {
            $item.ForeColor = $script:Colors.Muted
        }
        [void]$list.Items.Add($item)
    }
    $dialog.Controls.Add($list)

    $hint = New-Object System.Windows.Forms.Label
    $hint.AutoSize = $false
    $hint.Location = New-Object System.Drawing.Point(28, 438)
    $hint.Size = New-Object System.Drawing.Size(410, 38)
    $hint.ForeColor = $script:Colors.Muted
    $hint.Text = '口径：仅饭点提醒的推延计入不准点；自定义、单次和测试提醒推延不参与准点判定。'
    $dialog.Controls.Add($hint)

    $closeBtn = New-Object AppNoFocusButton
    $closeBtn.Text = '关闭'
    $closeBtn.Size = New-Object System.Drawing.Size(100, 36)
    $closeBtn.Location = New-Object System.Drawing.Point(488, 448)
    $closeBtn.BackColor = $script:Colors.Surface
    $closeBtn.ForeColor = $script:Colors.Text
    $closeBtn.FlatStyle = 'Flat'
    $closeBtn.FlatAppearance.BorderColor = $script:Colors.Border
    $closeBtn.FlatAppearance.BorderSize = 1
    $dialog.Controls.Add($closeBtn)
    $closeBtn.Add_Click({
        param($sender, $e)
        $sender.FindForm().Close()
    })

    $dialog.Add_Shown({
        param($sender, $e)
        Enable-WindowGlass -Form $sender
        Apply-AppButtonChrome -Root $sender
        Start-FormFadeIn -Form $sender -TargetOpacity 0.98
    })

    [void]$dialog.ShowDialog($OwnerForm)
}

function Get-FocusDoNotDisturb {
    if ($null -eq $script:Config -or $null -eq $script:Config.Preferences -or -not ($script:Config.Preferences.PSObject.Properties.Name -contains 'FocusDoNotDisturb')) {
        return [pscustomobject]@{
            Enabled = $false
            IdleSeconds = 60
            MaxDelayMinutes = 10
        }
    }

    return $script:Config.Preferences.FocusDoNotDisturb
}

function Get-FocusIdleSeconds {
    $focus = Get-FocusDoNotDisturb
    try {
        return [Math]::Max(3, [Math]::Min(60, [int]$focus.IdleSeconds))
    }
    catch {
        return 60
    }
}

function Get-FocusMaxDelayMinutes {
    $focus = Get-FocusDoNotDisturb
    try {
        return [Math]::Max(1, [Math]::Min(120, [int]$focus.MaxDelayMinutes))
    }
    catch {
        return 10
    }
}

function Get-UserIdleSeconds {
    try {
        return [Math]::Floor(([double][UserIdleTracker]::GetIdleMilliseconds()) / 1000)
    }
    catch {
        Write-AppLog -Event 'IdleCheckFailed' -Message $_.Exception.Message -Level 'WARN'
        return 999999
    }
}

function Test-FocusDoNotDisturbActive {
    $focus = Get-FocusDoNotDisturb
    return [bool]$focus.Enabled
}

function Get-FocusDoNotDisturbText {
    if (-not (Test-FocusDoNotDisturbActive)) {
        return '专注勿扰：关闭'
    }

    return ('专注勿扰：开启，静止 {0} 秒弹，最多延迟 {1} 分钟' -f (Get-FocusIdleSeconds), (Get-FocusMaxDelayMinutes))
}

function Get-TodayPauseUntil {
    if ($null -eq $script:Config -or -not ($script:Config.PSObject.Properties.Name -contains 'TodayPause') -or $null -eq $script:Config.TodayPause) {
        return $null
    }

    return Ensure-DateTime $script:Config.TodayPause.Until
}

function Test-TodayPauseActive {
    if ($null -eq $script:Config -or -not ($script:Config.PSObject.Properties.Name -contains 'TodayPause') -or $null -eq $script:Config.TodayPause) {
        return $false
    }

    if (-not [bool]$script:Config.TodayPause.Enabled) {
        return $false
    }

    $until = Get-TodayPauseUntil
    if ($null -eq $until) {
        return $false
    }

    if ($until -le [datetime]::Now) {
        $script:Config.TodayPause.Enabled = $false
        $script:Config.TodayPause.Until = $null
        Save-Config
        return $false
    }

    return $true
}

function Get-TodayPauseText {
    if (-not (Test-TodayPauseActive)) {
        return '今日暂停：关闭'
    }

    return ('今日暂停：开启，到 {0:MM-dd HH:mm}' -f (Get-TodayPauseUntil))
}

function Set-TodayPause {
    $until = ([datetime]::Today).AddDays(1)
    $script:Config.TodayPause.Enabled = $true
    $script:Config.TodayPause.Until = $until.ToString('o')
    Save-Config
    Update-MainStatus
    Write-AppLog -Event 'TodayPauseSet' -Message ('今日提醒暂停到 {0:yyyy-MM-dd HH:mm:ss}' -f $until)
    Show-Toast -Message '今日提醒已暂停，明天自动恢复' -Accent $script:Colors.Orange
}

function Clear-TodayPause {
    if ($null -eq $script:Config -or $null -eq $script:Config.TodayPause) {
        return
    }

    $script:Config.TodayPause.Enabled = $false
    $script:Config.TodayPause.Until = $null
    Save-Config
    Update-MainStatus
    Write-AppLog -Event 'TodayPauseCleared' -Message '今日暂停已取消'
    Show-Toast -Message '今日提醒已恢复' -Accent $script:Colors.Green
}

function Toggle-TodayPause {
    if (Test-TodayPauseActive) {
        Clear-TodayPause
        return
    }

    Set-TodayPause
}

function Test-FocusShouldDelay {
    param(
        [datetime]$Now,
        [datetime]$DueAt
    )

    if (-not (Test-FocusDoNotDisturbActive)) {
        return $false
    }

    if ($Now -ge $DueAt.AddMinutes((Get-FocusMaxDelayMinutes))) {
        return $false
    }

    return ((Get-UserIdleSeconds) -lt (Get-FocusIdleSeconds))
}

function Test-ReminderReady {
    param(
        [datetime]$Now,
        [datetime]$DueAt,
        [string]$LastFiredDate
    )

    if ($LastFiredDate -eq $Now.ToString('yyyy-MM-dd')) {
        return $false
    }

    if ($Now -lt $DueAt) {
        return $false
    }

    $windowMinutes = if (Test-FocusDoNotDisturbActive) {
        Get-FocusMaxDelayMinutes
    }
    else {
        5
    }

    if ($Now -gt $DueAt.AddMinutes($windowMinutes).AddMinutes(5)) {
        return $false
    }

    if (Test-FocusShouldDelay -Now $Now -DueAt $DueAt) {
        return $false
    }

    return $true
}

function Show-FocusDoNotDisturbDialog {
    param([System.Windows.Forms.Form]$OwnerForm)

    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = '专注勿扰'
    Set-FormThemeIdentity -Form $dialog -Suffix '专注勿扰'
    $dialog.StartPosition = 'CenterParent'
    $dialog.FormBorderStyle = 'FixedDialog'
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.ShowInTaskbar = $false
    $dialog.TopMost = $true
    $dialog.BackColor = $script:Colors.Surface
    $dialog.ClientSize = New-Object System.Drawing.Size(430, 220)
    $dialog.Font = New-Object System.Drawing.Font('Segoe UI', 10)

    $title = New-Object System.Windows.Forms.Label
    $title.Text = '专注勿扰'
    $title.AutoSize = $true
    $title.Location = New-Object System.Drawing.Point(24, 24)
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
    $title.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($title)

    $hint = New-Object System.Windows.Forms.Label
    $hint.AutoSize = $false
    $hint.Text = '提醒到点后，如果你正在动键盘或鼠标，会先不弹窗；检测到键盘和鼠标都静止 60 秒后再弹。'
    $hint.Location = New-Object System.Drawing.Point(26, 62)
    $hint.Size = New-Object System.Drawing.Size(372, 46)
    $hint.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($hint)

    $delayLabel = New-Object System.Windows.Forms.Label
    $delayLabel.Text = '最多延迟'
    $delayLabel.AutoSize = $true
    $delayLabel.Location = New-Object System.Drawing.Point(28, 128)
    $delayLabel.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($delayLabel)

    $delayBox = New-Object System.Windows.Forms.NumericUpDown
    $delayBox.Minimum = 1
    $delayBox.Maximum = 120
    $delayBox.Value = Get-FocusMaxDelayMinutes
    $delayBox.Location = New-Object System.Drawing.Point(112, 124)
    $delayBox.Size = New-Object System.Drawing.Size(80, 28)
    $delayBox.TextAlign = [System.Windows.Forms.HorizontalAlignment]::Center
    $dialog.Controls.Add($delayBox)

    $minuteLabel = New-Object System.Windows.Forms.Label
    $minuteLabel.Text = '分钟后强制弹出'
    $minuteLabel.AutoSize = $true
    $minuteLabel.Location = New-Object System.Drawing.Point(204, 128)
    $minuteLabel.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($minuteLabel)

    $ok = New-Object AppNoFocusButton
    $ok.Text = '保存'
    $ok.Size = New-Object System.Drawing.Size(96, 36)
    $ok.Location = New-Object System.Drawing.Point(206, 170)
    $ok.BackColor = $script:Colors.Blue
    $ok.ForeColor = [System.Drawing.Color]::White
    $ok.FlatStyle = 'Flat'
    $ok.FlatAppearance.BorderSize = 0
    $dialog.Controls.Add($ok)

    $cancel = New-Object AppNoFocusButton
    $cancel.Text = '取消'
    $cancel.Size = New-Object System.Drawing.Size(96, 36)
    $cancel.Location = New-Object System.Drawing.Point(310, 170)
    $cancel.BackColor = $script:Colors.Surface
    $cancel.ForeColor = $script:Colors.Text
    $cancel.FlatStyle = 'Flat'
    $cancel.FlatAppearance.BorderColor = $script:Colors.Border
    $cancel.FlatAppearance.BorderSize = 1
    $dialog.Controls.Add($cancel)

    $ok.Add_Click({
        param($sender, $e)
        $sender.FindForm().Tag = [int]$delayBox.Value
        $sender.FindForm().DialogResult = [System.Windows.Forms.DialogResult]::OK
        $sender.FindForm().Close()
    })

    $cancel.Add_Click({
        param($sender, $e)
        $sender.FindForm().DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $sender.FindForm().Close()
    })

    $dialog.Add_Shown({
        param($sender, $e)
        Enable-WindowGlass -Form $sender
        Start-FormFadeIn -Form $sender -TargetOpacity 0.98
    })

    $result = $dialog.ShowDialog($OwnerForm)
    if ($result -ne [System.Windows.Forms.DialogResult]::OK) {
        return $null
    }

    return [int]$dialog.Tag
}

function Show-WorkScheduleDialog {
    param([System.Windows.Forms.Form]$OwnerForm)

    $work = Get-WorkSchedule
    $mode = Get-WorkScheduleMode -Value $work.Mode

    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = '工作制'
    Set-FormThemeIdentity -Form $dialog -Suffix '工作制'
    $dialog.StartPosition = 'CenterParent'
    $dialog.FormBorderStyle = 'FixedDialog'
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.ShowInTaskbar = $false
    $dialog.TopMost = $true
    $dialog.BackColor = $script:Colors.Surface
    $dialog.ClientSize = New-Object System.Drawing.Size(460, 360)
    $dialog.Font = New-Object System.Drawing.Font('Segoe UI', 10)

    $title = New-Object System.Windows.Forms.Label
    $title.Text = '工作制'
    $title.AutoSize = $true
    $title.Location = New-Object System.Drawing.Point(24, 24)
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
    $title.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($title)

    $hint = New-Object System.Windows.Forms.Label
    $hint.AutoSize = $false
    $hint.Text = '工作制会影响本周吃饭打卡统计的应统计日期。'
    $hint.Location = New-Object System.Drawing.Point(26, 60)
    $hint.Size = New-Object System.Drawing.Size(404, 24)
    $hint.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($hint)

    $doubleRest = New-Object System.Windows.Forms.RadioButton
    $doubleRest.Text = '双休'
    $doubleRest.AutoSize = $true
    $doubleRest.Location = New-Object System.Drawing.Point(30, 100)
    $doubleRest.BackColor = $script:Colors.Surface
    $doubleRest.ForeColor = $script:Colors.Text
    $doubleRest.Checked = ($mode -eq 'DoubleRest')
    $dialog.Controls.Add($doubleRest)

    $singleRest = New-Object System.Windows.Forms.RadioButton
    $singleRest.Text = '单休'
    $singleRest.AutoSize = $true
    $singleRest.Location = New-Object System.Drawing.Point(30, 140)
    $singleRest.BackColor = $script:Colors.Surface
    $singleRest.ForeColor = $script:Colors.Text
    $singleRest.Checked = ($mode -eq 'SingleRest')
    $dialog.Controls.Add($singleRest)

    $singlePanel = New-Object System.Windows.Forms.Panel
    $singlePanel.Location = New-Object System.Drawing.Point(126, 132)
    $singlePanel.Size = New-Object System.Drawing.Size(210, 34)
    $singlePanel.BackColor = $script:Colors.Surface
    $dialog.Controls.Add($singlePanel)

    $singleSaturday = New-Object System.Windows.Forms.RadioButton
    $singleSaturday.Text = '周六休'
    $singleSaturday.AutoSize = $true
    $singleSaturday.Location = New-Object System.Drawing.Point(0, 6)
    $singleSaturday.BackColor = $script:Colors.Surface
    $singleSaturday.ForeColor = $script:Colors.Text
    $singleSaturday.Checked = ((Get-WeekendDay -Value $work.SingleRestDay -Default 'Sunday') -eq 'Saturday')
    $singlePanel.Controls.Add($singleSaturday)

    $singleSunday = New-Object System.Windows.Forms.RadioButton
    $singleSunday.Text = '周日休'
    $singleSunday.AutoSize = $true
    $singleSunday.Location = New-Object System.Drawing.Point(90, 6)
    $singleSunday.BackColor = $script:Colors.Surface
    $singleSunday.ForeColor = $script:Colors.Text
    $singleSunday.Checked = (-not $singleSaturday.Checked)
    $singlePanel.Controls.Add($singleSunday)

    $bigSmall = New-Object System.Windows.Forms.RadioButton
    $bigSmall.Text = '大小周'
    $bigSmall.AutoSize = $true
    $bigSmall.Location = New-Object System.Drawing.Point(30, 184)
    $bigSmall.BackColor = $script:Colors.Surface
    $bigSmall.ForeColor = $script:Colors.Text
    $bigSmall.Checked = ($mode -eq 'BigSmall')
    $dialog.Controls.Add($bigSmall)

    $bigPanel = New-Object System.Windows.Forms.Panel
    $bigPanel.Location = New-Object System.Drawing.Point(126, 176)
    $bigPanel.Size = New-Object System.Drawing.Size(300, 34)
    $bigPanel.BackColor = $script:Colors.Surface
    $dialog.Controls.Add($bigPanel)

    $bigSaturday = New-Object System.Windows.Forms.RadioButton
    $bigSaturday.Text = '小周周六上班'
    $bigSaturday.AutoSize = $true
    $bigSaturday.Location = New-Object System.Drawing.Point(0, 6)
    $bigSaturday.BackColor = $script:Colors.Surface
    $bigSaturday.ForeColor = $script:Colors.Text
    $bigSaturday.Checked = ((Get-WeekendDay -Value $work.BigSmallWorkDay -Default 'Saturday') -eq 'Saturday')
    $bigPanel.Controls.Add($bigSaturday)

    $bigSunday = New-Object System.Windows.Forms.RadioButton
    $bigSunday.Text = '小周周日上班'
    $bigSunday.AutoSize = $true
    $bigSunday.Location = New-Object System.Drawing.Point(130, 6)
    $bigSunday.BackColor = $script:Colors.Surface
    $bigSunday.ForeColor = $script:Colors.Text
    $bigSunday.Checked = (-not $bigSaturday.Checked)
    $bigPanel.Controls.Add($bigSunday)

    $preview = New-Object System.Windows.Forms.Label
    $preview.AutoSize = $false
    $preview.Location = New-Object System.Drawing.Point(28, 236)
    $preview.Size = New-Object System.Drawing.Size(400, 34)
    $preview.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($preview)

    $updatePreview = {
        if ($doubleRest.Checked) {
            $preview.Text = '当前选择：周一到周五统计，周六周日不统计。'
        }
        elseif ($singleRest.Checked) {
            $restText = if ($singleSaturday.Checked) { '周六' } else { '周日' }
            $preview.Text = ('当前选择：{0}休，另一个周末日计入统计。' -f $restText)
        }
        else {
            $workText = if ($bigSunday.Checked) { '周日' } else { '周六' }
            $preview.Text = ('当前选择：小周{0}上班，大周周末不统计。' -f $workText)
        }
    }

    foreach ($control in @($doubleRest, $singleRest, $singleSaturday, $singleSunday, $bigSmall, $bigSaturday, $bigSunday)) {
        $control.Add_CheckedChanged({ & $updatePreview })
    }
    $singleSaturday.Add_CheckedChanged({
        if ($singleSaturday.Checked) {
            $singleRest.Checked = $true
        }
    })
    $singleSaturday.Add_Click({ $singleRest.Checked = $true })
    $singleSunday.Add_CheckedChanged({
        if ($singleSunday.Checked) {
            $singleRest.Checked = $true
        }
    })
    $singleSunday.Add_Click({ $singleRest.Checked = $true })
    $bigSaturday.Add_CheckedChanged({
        if ($bigSaturday.Checked) {
            $bigSmall.Checked = $true
        }
    })
    $bigSaturday.Add_Click({ $bigSmall.Checked = $true })
    $bigSunday.Add_CheckedChanged({
        if ($bigSunday.Checked) {
            $bigSmall.Checked = $true
        }
    })
    $bigSunday.Add_Click({ $bigSmall.Checked = $true })
    & $updatePreview

    $saveBtn = New-Object AppNoFocusButton
    $saveBtn.Text = '保存'
    $saveBtn.Size = New-Object System.Drawing.Size(96, 36)
    $saveBtn.Location = New-Object System.Drawing.Point(248, 304)
    $saveBtn.BackColor = $script:Colors.Blue
    $saveBtn.ForeColor = [System.Drawing.Color]::White
    $saveBtn.FlatStyle = 'Flat'
    $saveBtn.FlatAppearance.BorderSize = 0
    $dialog.Controls.Add($saveBtn)

    $cancel = New-Object AppNoFocusButton
    $cancel.Text = '取消'
    $cancel.Size = New-Object System.Drawing.Size(96, 36)
    $cancel.Location = New-Object System.Drawing.Point(352, 304)
    $cancel.BackColor = $script:Colors.Surface
    $cancel.ForeColor = $script:Colors.Text
    $cancel.FlatStyle = 'Flat'
    $cancel.FlatAppearance.BorderColor = $script:Colors.Border
    $cancel.FlatAppearance.BorderSize = 1
    $dialog.Controls.Add($cancel)

    $saveBtn.Add_Click({
        param($sender, $e)

        if ($doubleRest.Checked) {
            $script:Config.Preferences.WorkSchedule.Mode = 'DoubleRest'
        }
        elseif ($singleRest.Checked) {
            $script:Config.Preferences.WorkSchedule.Mode = 'SingleRest'
            $script:Config.Preferences.WorkSchedule.SingleRestDay = if ($singleSaturday.Checked) { 'Saturday' } else { 'Sunday' }
        }
        else {
            $script:Config.Preferences.WorkSchedule.Mode = 'BigSmall'
            $script:Config.Preferences.WorkSchedule.BigSmallWorkDay = if ($bigSunday.Checked) { 'Sunday' } else { 'Saturday' }
            if ([string]::IsNullOrWhiteSpace([string]$script:Config.Preferences.WorkSchedule.BigSmallAnchorMonday)) {
                $script:Config.Preferences.WorkSchedule.BigSmallAnchorMonday = (Get-WeekMonday -Date (Get-Date)).ToString('yyyy-MM-dd')
            }
        }

        Save-Config
        Update-MainStatus
        Update-TrayStats
        Write-AppLog -Event 'WorkScheduleSaved' -Message (Get-WorkScheduleText)
        Show-Toast -Message (Get-WorkScheduleText) -Accent $script:Colors.Green
        $sender.FindForm().DialogResult = [System.Windows.Forms.DialogResult]::OK
        $sender.FindForm().Close()
    })

    $cancel.Add_Click({
        param($sender, $e)
        $sender.FindForm().DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $sender.FindForm().Close()
    })

    $dialog.Add_Shown({
        param($sender, $e)
        Enable-WindowGlass -Form $sender
        Start-FormFadeIn -Form $sender -TargetOpacity 0.98
    })

    [void]$dialog.ShowDialog($OwnerForm)
}

function Play-ReminderSound {
    param([bool]$Strong = $false)

    try {
        if ($Strong) {
            [System.Media.SystemSounds]::Exclamation.Play()
            Start-Sleep -Milliseconds 180
            [System.Media.SystemSounds]::Exclamation.Play()
            return
        }

        [System.Media.SystemSounds]::Asterisk.Play()
    }
    catch {
        Write-AppLog -Event 'SoundFailed' -Message $_.Exception.Message -Level 'WARN'
    }
}

function Show-CustomRemindersDialog {
    param([System.Windows.Forms.Form]$OwnerForm)

    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = '自定义提醒'
    Set-FormThemeIdentity -Form $dialog -Suffix '自定义提醒'
    $dialog.StartPosition = 'CenterParent'
    $dialog.FormBorderStyle = 'FixedDialog'
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.ClientSize = New-Object System.Drawing.Size(760, 620)
    $dialog.BackColor = $script:Colors.Background
    $dialog.Font = New-Object System.Drawing.Font('Segoe UI', 10)
    $dialog.Opacity = 0
    $dialog.Tag = [pscustomobject]@{
        RepeatMinutes = 0
        SelectedTemplate = $null
    }

    $title = New-Object System.Windows.Forms.Label
    $title.Text = '自定义提醒'
    $title.AutoSize = $true
    $title.Location = New-Object System.Drawing.Point(24, 18)
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold)
    $title.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($title)

    $list = New-Object System.Windows.Forms.ListBox
    $list.Location = New-Object System.Drawing.Point(24, 86)
    $list.Size = New-Object System.Drawing.Size(292, 318)
    $list.BackColor = $script:Colors.Surface
    $list.ForeColor = $script:Colors.Text
    $list.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $dialog.Controls.Add($list)

    $templateLabel = New-Object System.Windows.Forms.Label
    $templateLabel.Text = '模板'
    $templateLabel.AutoSize = $true
    $templateLabel.Location = New-Object System.Drawing.Point(346, 58)
    $templateLabel.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($templateLabel)

    $templateButtons = @(
        [pscustomobject]@{ Text = '会议'; Title = '会议提醒'; Message = '会议时间到了，准备进入会议。'; Hour = 0; Minute = 30; Mode = 'Relative'; Next = @(10, 15, 30, 60); Repeat = @(0) },
        [pscustomobject]@{ Text = '喝水'; Title = '喝水提醒'; Message = '该喝水了，起来活动一下。'; Hour = 0; Minute = 45; Mode = 'Relative'; Next = @(15, 30, 45, 60); Repeat = @(30, 45, 60, 90) },
        [pscustomobject]@{ Text = '下班'; Title = '下班提醒'; Message = '到点了，收尾一下准备下班。'; Hour = 18; Minute = 0; Mode = 'ClockTime'; Next = @(30, 60, 90); Repeat = @(0) },
        [pscustomobject]@{ Text = '吃药'; Title = '吃药提醒'; Message = '该吃药了，别忘了喝水。'; Hour = 12; Minute = 30; Mode = 'ClockTime'; Next = @(15, 30, 60); Repeat = @(240, 360, 480, 720) },
        [pscustomobject]@{ Text = '脚本'; Title = '脚本提醒'; Message = '该检查并运行脚本了。'; Hour = 9; Minute = 0; Mode = 'ClockTime'; Next = @(15, 30, 60, 120); Repeat = @(30, 60, 120, 240) }
    )
    $templateLeft = 386
    foreach ($template in $templateButtons) {
        $templateBtn = New-Object AppNoFocusButton
        $templateBtn.Text = $template.Text
        $templateBtn.Size = New-Object System.Drawing.Size(58, 26)
        $templateBtn.Location = New-Object System.Drawing.Point($templateLeft, 53)
        $templateBtn.BackColor = $script:Colors.Surface
        $templateBtn.ForeColor = $script:Colors.Text
        $templateBtn.FlatStyle = 'Flat'
        $templateBtn.FlatAppearance.BorderColor = $script:Colors.Border
        $templateBtn.FlatAppearance.BorderSize = 1
        $templateBtn.Tag = $template
        $dialog.Controls.Add($templateBtn)
        $templateBtn.Add_Click({
            param($sender, $e)
            $data = $sender.Tag
            $list.ClearSelected()
            $nameBox.Text = [string]$data.Title
            $messageBox.Text = [string]$data.Message
            $enabled.Checked = $true
            $sound.Checked = $false
            $strong.Checked = $false
            $baseNow = [datetime]::Now
            $candidate = if ([string]$data.Mode -eq 'ClockTime') {
                Get-SingleReminderCandidate -Hour ([int]$data.Hour) -Minute ([int]$data.Minute) -ScheduleMode 'ClockTime' -BaseNow $baseNow
            }
            else {
                Get-SingleReminderCandidate -Hour ([int]$data.Hour) -Minute ([int]$data.Minute) -ScheduleMode 'Relative' -BaseNow $baseNow
            }
            $dateBox.Value = $candidate.Date
            $timeBox.Value = [datetime]::Today.Add($candidate.TimeOfDay)
            $sender.FindForm().Tag.RepeatMinutes = 0
            & $showTemplateOptions -Template $data
            $error.Text = '已套用模板，确认时间后按保存将添加提醒。'
        })
        $templateLeft += 70
    }

    $formatQuickMinutes = {
        param([int]$Minutes)
        if ($Minutes -ge 60 -and ($Minutes % 60) -eq 0) {
            return ('{0}小时' -f [int]($Minutes / 60))
        }
        return ('{0}分' -f $Minutes)
    }

    $nextQuickLabel = New-Object System.Windows.Forms.Label
    $nextQuickLabel.Text = '下一次'
    $nextQuickLabel.AutoSize = $true
    $nextQuickLabel.Location = New-Object System.Drawing.Point(346, 88)
    $nextQuickLabel.ForeColor = $script:Colors.Muted
    $nextQuickLabel.Visible = $false
    $dialog.Controls.Add($nextQuickLabel)

    $repeatQuickLabel = New-Object System.Windows.Forms.Label
    $repeatQuickLabel.Text = '循环'
    $repeatQuickLabel.AutoSize = $true
    $repeatQuickLabel.Location = New-Object System.Drawing.Point(346, 118)
    $repeatQuickLabel.ForeColor = $script:Colors.Muted
    $repeatQuickLabel.Visible = $false
    $dialog.Controls.Add($repeatQuickLabel)

    $quickButtonHandler = {
        param($sender, $e)
        $data = $sender.Tag
        $minutes = [int]$data.Minutes
        $isRepeat = [bool]$data.Repeat
        $candidate = ([datetime]::Now).AddMinutes($minutes)
        $dateBox.Value = $candidate.Date
        $timeBox.Value = [datetime]::Today.Add($candidate.TimeOfDay)
        $sender.FindForm().Tag.RepeatMinutes = if ($isRepeat) { $minutes } else { 0 }
        $error.Text = if ($isRepeat) {
            ('已设置循环：每 {0} 提醒一次，按保存将添加提醒。' -f (& $formatQuickMinutes $minutes))
        }
        else {
            ('已设置下一次：{0:HH:mm} 提醒一次，按保存将添加提醒。' -f $candidate)
        }
    }

    $nextQuickButtons = New-Object System.Collections.Generic.List[object]
    $repeatQuickButtons = New-Object System.Collections.Generic.List[object]
    for ($i = 0; $i -lt 4; $i++) {
        $nextBtn = New-Object AppNoFocusButton
        $nextBtn.Size = New-Object System.Drawing.Size(64, 24)
        $nextBtn.Location = New-Object System.Drawing.Point((400 + ($i * 74)), 84)
        $nextBtn.BackColor = $script:Colors.Surface
        $nextBtn.ForeColor = $script:Colors.Text
        $nextBtn.FlatStyle = 'Flat'
        $nextBtn.FlatAppearance.BorderColor = $script:Colors.Border
        $nextBtn.FlatAppearance.BorderSize = 1
        $nextBtn.Visible = $false
        $nextBtn.Add_Click($quickButtonHandler)
        $dialog.Controls.Add($nextBtn)
        $nextQuickButtons.Add($nextBtn)

        $repeatBtn = New-Object AppNoFocusButton
        $repeatBtn.Size = New-Object System.Drawing.Size(64, 24)
        $repeatBtn.Location = New-Object System.Drawing.Point((400 + ($i * 74)), 114)
        $repeatBtn.BackColor = $script:Colors.Surface
        $repeatBtn.ForeColor = $script:Colors.Text
        $repeatBtn.FlatStyle = 'Flat'
        $repeatBtn.FlatAppearance.BorderColor = $script:Colors.Border
        $repeatBtn.FlatAppearance.BorderSize = 1
        $repeatBtn.Visible = $false
        $repeatBtn.Add_Click($quickButtonHandler)
        $dialog.Controls.Add($repeatBtn)
        $repeatQuickButtons.Add($repeatBtn)
    }

    $showTemplateOptions = {
        param([object]$Template)

        $dialog.Tag.SelectedTemplate = $Template.Text
        $nextValues = @($Template.Next | Where-Object { [int]$_ -gt 0 })
        $repeatValues = @($Template.Repeat | Where-Object { [int]$_ -gt 0 })

        $nextQuickLabel.Visible = ($nextValues.Count -gt 0)
        for ($i = 0; $i -lt $nextQuickButtons.Count; $i++) {
            $button = $nextQuickButtons[$i]
            if ($i -lt $nextValues.Count) {
                $minutes = [int]$nextValues[$i]
                $button.Text = & $formatQuickMinutes $minutes
                $button.Tag = [pscustomobject]@{ Minutes = $minutes; Repeat = $false }
                $button.Visible = $true
            }
            else {
                $button.Visible = $false
            }
        }

        $repeatQuickLabel.Visible = ($repeatValues.Count -gt 0)
        for ($i = 0; $i -lt $repeatQuickButtons.Count; $i++) {
            $button = $repeatQuickButtons[$i]
            if ($i -lt $repeatValues.Count) {
                $minutes = [int]$repeatValues[$i]
                $button.Text = & $formatQuickMinutes $minutes
                $button.Tag = [pscustomobject]@{ Minutes = $minutes; Repeat = $true }
                $button.Visible = $true
            }
            else {
                $button.Visible = $false
            }
        }
    }

    $enabled = New-Object System.Windows.Forms.CheckBox
    $enabled.Text = '启用'
    $enabled.Checked = $true
    $enabled.Location = New-Object System.Drawing.Point(346, 148)
    $enabled.Size = New-Object System.Drawing.Size(86, 24)
    $enabled.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($enabled)

    $sound = New-Object System.Windows.Forms.CheckBox
    $sound.Text = '播放声音'
    $sound.Checked = $false
    $sound.Location = New-Object System.Drawing.Point(438, 148)
    $sound.Size = New-Object System.Drawing.Size(104, 24)
    $sound.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($sound)

    $strong = New-Object System.Windows.Forms.CheckBox
    $strong.Text = '强提醒'
    $strong.Checked = $false
    $strong.Location = New-Object System.Drawing.Point(548, 148)
    $strong.Size = New-Object System.Drawing.Size(94, 24)
    $strong.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($strong)

    $dateLabel = New-Object System.Windows.Forms.Label
    $dateLabel.Text = '日期'
    $dateLabel.AutoSize = $true
    $dateLabel.Location = New-Object System.Drawing.Point(346, 186)
    $dateLabel.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($dateLabel)

    $dateBox = New-Object System.Windows.Forms.DateTimePicker
    $dateBox.Format = [System.Windows.Forms.DateTimePickerFormat]::Custom
    $dateBox.CustomFormat = 'yyyy-MM-dd'
    $dateBox.Value = [datetime]::Today
    $dateBox.Location = New-Object System.Drawing.Point(346, 212)
    $dateBox.Size = New-Object System.Drawing.Size(140, 26)
    $dialog.Controls.Add($dateBox)

    $timeLabel = New-Object System.Windows.Forms.Label
    $timeLabel.Text = '时间'
    $timeLabel.AutoSize = $true
    $timeLabel.Location = New-Object System.Drawing.Point(500, 186)
    $timeLabel.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($timeLabel)

    $timeBox = New-Object System.Windows.Forms.DateTimePicker
    $timeBox.Format = [System.Windows.Forms.DateTimePickerFormat]::Custom
    $timeBox.CustomFormat = 'HH:mm'
    $timeBox.ShowUpDown = $true
    $timeBox.Value = [datetime]::Today.AddHours(9)
    $timeBox.Location = New-Object System.Drawing.Point(500, 212)
    $timeBox.Size = New-Object System.Drawing.Size(164, 26)
    $dialog.Controls.Add($timeBox)

    $nameLabel = New-Object System.Windows.Forms.Label
    $nameLabel.Text = '标题'
    $nameLabel.AutoSize = $true
    $nameLabel.Location = New-Object System.Drawing.Point(346, 258)
    $nameLabel.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($nameLabel)

    $nameBox = New-Object System.Windows.Forms.TextBox
    $nameBox.Location = New-Object System.Drawing.Point(346, 284)
    $nameBox.Size = New-Object System.Drawing.Size(358, 26)
    $nameBox.Text = '自定义提醒'
    $dialog.Controls.Add($nameBox)

    $messageLabel = New-Object System.Windows.Forms.Label
    $messageLabel.Text = '提醒内容'
    $messageLabel.AutoSize = $true
    $messageLabel.Location = New-Object System.Drawing.Point(346, 330)
    $messageLabel.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($messageLabel)

    $messageBox = New-Object System.Windows.Forms.TextBox
    $messageBox.Location = New-Object System.Drawing.Point(346, 356)
    $messageBox.Size = New-Object System.Drawing.Size(358, 88)
    $messageBox.Multiline = $true
    $messageBox.ScrollBars = [System.Windows.Forms.ScrollBars]::Vertical
    $messageBox.Text = '你设置的自定义提醒时间到了。'
    $dialog.Controls.Add($messageBox)

    $error = New-Object System.Windows.Forms.Label
    $error.AutoSize = $false
    $error.Text = ''
    $error.Location = New-Object System.Drawing.Point(24, 514)
    $error.Size = New-Object System.Drawing.Size(700, 22)
    $error.ForeColor = [System.Drawing.Color]::FromArgb(220, 38, 38)
    $dialog.Controls.Add($error)

    $newBtn = New-Object AppNoFocusButton
    $newBtn.Text = '新增'
    $newBtn.Size = New-Object System.Drawing.Size(92, 36)
    $newBtn.Location = New-Object System.Drawing.Point(24, 550)
    $newBtn.BackColor = $script:Colors.Green
    $newBtn.ForeColor = [System.Drawing.Color]::White
    $newBtn.FlatStyle = 'Flat'
    $newBtn.FlatAppearance.BorderSize = 0
    $dialog.Controls.Add($newBtn)

    $saveBtn = New-Object AppNoFocusButton
    $saveBtn.Text = '保存'
    $saveBtn.Size = New-Object System.Drawing.Size(92, 36)
    $saveBtn.Location = New-Object System.Drawing.Point(544, 550)
    $saveBtn.BackColor = $script:Colors.Blue
    $saveBtn.ForeColor = [System.Drawing.Color]::White
    $saveBtn.FlatStyle = 'Flat'
    $saveBtn.FlatAppearance.BorderSize = 0
    $dialog.Controls.Add($saveBtn)

    $deleteBtn = New-Object AppNoFocusButton
    $deleteBtn.Text = '删除'
    $deleteBtn.Size = New-Object System.Drawing.Size(92, 36)
    $deleteBtn.Location = New-Object System.Drawing.Point(124, 550)
    $deleteBtn.BackColor = $script:Colors.OrangeSoft
    $deleteBtn.ForeColor = $script:Colors.Orange
    $deleteBtn.FlatStyle = 'Flat'
    $deleteBtn.FlatAppearance.BorderColor = $script:Colors.Border
    $deleteBtn.FlatAppearance.BorderSize = 1
    $dialog.Controls.Add($deleteBtn)

    $batchDeleteBtn = New-Object AppNoFocusButton
    $batchDeleteBtn.Text = '批量删除'
    $batchDeleteBtn.Size = New-Object System.Drawing.Size(92, 36)
    $batchDeleteBtn.Location = New-Object System.Drawing.Point(224, 550)
    $batchDeleteBtn.BackColor = $script:Colors.OrangeSoft
    $batchDeleteBtn.ForeColor = $script:Colors.Orange
    $batchDeleteBtn.FlatStyle = 'Flat'
    $batchDeleteBtn.FlatAppearance.BorderColor = $script:Colors.Border
    $batchDeleteBtn.FlatAppearance.BorderSize = 1
    $dialog.Controls.Add($batchDeleteBtn)

    $closeBtn = New-Object AppNoFocusButton
    $closeBtn.Text = '关闭'
    $closeBtn.Size = New-Object System.Drawing.Size(92, 36)
    $closeBtn.Location = New-Object System.Drawing.Point(644, 550)
    $closeBtn.BackColor = $script:Colors.Surface
    $closeBtn.ForeColor = $script:Colors.Text
    $closeBtn.FlatStyle = 'Flat'
    $closeBtn.FlatAppearance.BorderColor = $script:Colors.Border
    $closeBtn.FlatAppearance.BorderSize = 1
    $dialog.Controls.Add($closeBtn)

    $refreshList = {
        $selectedId = $null
        $itemsBefore = Get-CustomReminderList
        if ($list.SelectedIndex -ge 0 -and $list.SelectedIndex -lt @($itemsBefore).Count) {
            $selectedId = @($itemsBefore)[$list.SelectedIndex].Id
        }

        $list.Items.Clear()
        foreach ($item in (Get-CustomReminderList)) {
            [void]$list.Items.Add((Get-CustomReminderDisplayText -Item $item))
        }

        if ($selectedId) {
            $itemsAfter = Get-CustomReminderList
            for ($i = 0; $i -lt @($itemsAfter).Count; $i++) {
                if (@($itemsAfter)[$i].Id -eq $selectedId) {
                    $list.SelectedIndex = $i
                    break
                }
            }
        }
    }

    $loadSelected = {
        $items = Get-CustomReminderList
        if ($list.SelectedIndex -lt 0 -or $list.SelectedIndex -ge @($items).Count) {
            return
        }

        $item = @($items)[$list.SelectedIndex]
        $dueAt = Get-CustomReminderDueAt -Item $item
        if ($null -ne $dueAt) {
            $dateBox.Value = $dueAt.Date
            $timeBox.Value = [datetime]::Today.Add($dueAt.TimeOfDay)
        }
        else {
            $dateBox.Value = [datetime]::Today
            $parts = Get-DailyReminderTimeParts -TimeText $item.Time -DefaultHour 9 -DefaultMinute 0
            $timeBox.Value = [datetime]::Today.AddHours([double]$parts.Hour).AddMinutes([double]$parts.Minute)
        }
        $nameBox.Text = [string]$item.Title
        $messageBox.Text = [string]$item.Message
        $enabled.Checked = [bool]$item.Enabled
        $strong.Checked = [bool]$item.Strong
        $sound.Checked = [bool]$item.Sound
        $dialog.Tag.RepeatMinutes = Get-CustomReminderRepeatMinutes -Item $item
        $nextQuickLabel.Visible = $false
        $repeatQuickLabel.Visible = $false
        foreach ($button in $nextQuickButtons) {
            $button.Visible = $false
        }
        foreach ($button in $repeatQuickButtons) {
            $button.Visible = $false
        }
        $error.Text = if ([int]$dialog.Tag.RepeatMinutes -gt 0) {
            ('当前为循环提醒：每 {0} 提醒一次。' -f (& $formatQuickMinutes ([int]$dialog.Tag.RepeatMinutes)))
        }
        else {
            ''
        }
    }

    $list.Add_SelectedIndexChanged({ & $loadSelected })

    $newBtn.Add_Click({
        $list.ClearSelected()
        $dateBox.Value = [datetime]::Today
        $timeBox.Value = [datetime]::Today.AddHours(9)
        $nameBox.Text = '自定义提醒'
        $messageBox.Text = '你设置的自定义提醒时间到了。'
        $enabled.Checked = $true
        $sound.Checked = $false
        $strong.Checked = $false
        $dialog.Tag.RepeatMinutes = 0
        $nextQuickLabel.Visible = $false
        $repeatQuickLabel.Visible = $false
        foreach ($button in $nextQuickButtons) {
            $button.Visible = $false
        }
        foreach ($button in $repeatQuickButtons) {
            $button.Visible = $false
        }
        $error.Text = ''
        $nameBox.Focus()
        $nameBox.SelectAll()
    })

    $saveBtn.Add_Click({
        $titleText = $nameBox.Text.Trim()
        $messageText = $messageBox.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($titleText)) {
            $error.Text = '标题不能为空。'
            return
        }
        if ([string]::IsNullOrWhiteSpace($messageText)) {
            $messageText = '你设置的自定义提醒时间到了。'
        }

        $scheduledAt = $dateBox.Value.Date.Add($timeBox.Value.TimeOfDay)
        $timeText = $scheduledAt.ToString('HH:mm')
        $atText = $scheduledAt.ToString('o')
        $repeatMinutes = [Math]::Max(0, [int]$dialog.Tag.RepeatMinutes)
        $items = Get-CustomReminderList
        if ($list.SelectedIndex -ge 0 -and $list.SelectedIndex -lt @($items).Count) {
            $item = @($items)[$list.SelectedIndex]
            $changed = ([string]$item.At -ne $atText) -or ([string]$item.Time -ne $timeText) -or ([string]$item.Title -ne $titleText) -or ((Get-CustomReminderRepeatMinutes -Item $item) -ne $repeatMinutes)
            $item.Enabled = [bool]$enabled.Checked
            $item.At = $atText
            $item.Time = $timeText
            $item.Title = $titleText
            $item.Message = $messageText
            $item.Strong = [bool]$strong.Checked
            $item.Sound = [bool]$sound.Checked
            $item | Add-Member -MemberType NoteProperty -Name RepeatMinutes -Value $repeatMinutes -Force
            if ($changed) {
                $item.LastFiredDate = $null
            }
            $script:Config.CustomReminders = @($items)
        }
        else {
            $newItem = New-CustomReminder -At $atText -TimeText $timeText -Title $titleText -Message $messageText -Enabled ([bool]$enabled.Checked) -Strong ([bool]$strong.Checked) -Sound ([bool]$sound.Checked) -RepeatMinutes $repeatMinutes
            $script:Config.CustomReminders = @($items) + $newItem
        }

        Save-Config
        Update-MainStatus
        Write-AppLog -Event 'CustomReminderSaved' -Message (Get-NextCustomText)
        & $refreshList
        Show-Toast -Message '自定义提醒已保存' -Accent $script:Colors.Green
    })

    $deleteBtn.Add_Click({
        $items = Get-CustomReminderList
        if ($list.SelectedIndex -lt 0 -or $list.SelectedIndex -ge @($items).Count) {
            $error.Text = '先选中一个提醒再删除。'
            return
        }

        $removeId = @($items)[$list.SelectedIndex].Id
        $script:Config.CustomReminders = @($items | Where-Object { $_.Id -ne $removeId })
        Save-Config
        Update-MainStatus
        Write-AppLog -Event 'CustomReminderDeleted' -Message ('Id={0}' -f $removeId)
        $list.ClearSelected()
        & $refreshList
    })

    $batchDeleteBtn.Add_Click({
        $items = Get-CustomReminderList
        if (@($items).Count -eq 0) {
            $error.Text = '没有可删除的提醒。'
            return
        }

        $batchDialog = New-Object System.Windows.Forms.Form
        $batchDialog.Text = '批量删除提醒'
        Set-FormThemeIdentity -Form $batchDialog -Suffix '批量删除提醒'
        $batchDialog.StartPosition = 'CenterParent'
        $batchDialog.FormBorderStyle = 'FixedDialog'
        $batchDialog.MaximizeBox = $false
        $batchDialog.MinimizeBox = $false
        $batchDialog.ClientSize = New-Object System.Drawing.Size(460, 420)
        $batchDialog.BackColor = $script:Colors.Background
        $batchDialog.Font = New-Object System.Drawing.Font('Segoe UI', 10)

        $batchTitle = New-Object System.Windows.Forms.Label
        $batchTitle.Text = '勾选要删除的提醒'
        $batchTitle.AutoSize = $true
        $batchTitle.Location = New-Object System.Drawing.Point(20, 16)
        $batchTitle.Font = New-Object System.Drawing.Font('Segoe UI', 12, [System.Drawing.FontStyle]::Bold)
        $batchTitle.ForeColor = $script:Colors.Text
        $batchDialog.Controls.Add($batchTitle)

        $checkList = New-Object System.Windows.Forms.CheckedListBox
        $checkList.Location = New-Object System.Drawing.Point(20, 50)
        $checkList.Size = New-Object System.Drawing.Size(420, 300)
        $checkList.BackColor = $script:Colors.Surface
        $checkList.ForeColor = $script:Colors.Text
        $checkList.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
        $checkList.CheckOnClick = $true
        $batchDialog.Controls.Add($checkList)

        foreach ($item in $items) {
            [void]$checkList.Items.Add((Get-CustomReminderDisplayText -Item $item))
        }

        $selectAllBtn = New-Object AppNoFocusButton
        $selectAllBtn.Text = '全选'
        $selectAllBtn.Size = New-Object System.Drawing.Size(80, 32)
        $selectAllBtn.Location = New-Object System.Drawing.Point(20, 370)
        $selectAllBtn.BackColor = $script:Colors.Surface
        $selectAllBtn.ForeColor = $script:Colors.Text
        $selectAllBtn.FlatStyle = 'Flat'
        $selectAllBtn.FlatAppearance.BorderColor = $script:Colors.Border
        $selectAllBtn.FlatAppearance.BorderSize = 1
        $batchDialog.Controls.Add($selectAllBtn)
        $selectAllBtn.Add_Click({
            for ($i = 0; $i -lt $checkList.Items.Count; $i++) {
                $checkList.SetItemChecked($i, $true)
            }
        })

        $deselectAllBtn = New-Object AppNoFocusButton
        $deselectAllBtn.Text = '取消全选'
        $deselectAllBtn.Size = New-Object System.Drawing.Size(80, 32)
        $deselectAllBtn.Location = New-Object System.Drawing.Point(108, 370)
        $deselectAllBtn.BackColor = $script:Colors.Surface
        $deselectAllBtn.ForeColor = $script:Colors.Text
        $deselectAllBtn.FlatStyle = 'Flat'
        $deselectAllBtn.FlatAppearance.BorderColor = $script:Colors.Border
        $deselectAllBtn.FlatAppearance.BorderSize = 1
        $batchDialog.Controls.Add($deselectAllBtn)
        $deselectAllBtn.Add_Click({
            for ($i = 0; $i -lt $checkList.Items.Count; $i++) {
                $checkList.SetItemChecked($i, $false)
            }
        })

        $batchConfirmBtn = New-Object AppNoFocusButton
        $batchConfirmBtn.Text = '删除所选'
        $batchConfirmBtn.Size = New-Object System.Drawing.Size(100, 32)
        $batchConfirmBtn.Location = New-Object System.Drawing.Point(240, 370)
        $batchConfirmBtn.BackColor = $script:Colors.OrangeSoft
        $batchConfirmBtn.ForeColor = $script:Colors.Orange
        $batchConfirmBtn.FlatStyle = 'Flat'
        $batchConfirmBtn.FlatAppearance.BorderColor = $script:Colors.Border
        $batchConfirmBtn.FlatAppearance.BorderSize = 1
        $batchDialog.Controls.Add($batchConfirmBtn)
        $batchConfirmBtn.Add_Click({
            $checkedIds = New-Object System.Collections.Generic.List[string]
            for ($i = 0; $i -lt $checkList.Items.Count; $i++) {
                if ($checkList.GetItemChecked($i)) {
                    $checkedIds.Add(@($items)[$i].Id)
                }
            }

            if ($checkedIds.Count -eq 0) {
                return
            }

            $currentItems = Get-CustomReminderList
            $filtered = @($currentItems | Where-Object { $checkedIds -notcontains $_.Id })
            $script:Config.CustomReminders = $filtered
            Save-Config
            Update-MainStatus
            foreach ($id in $checkedIds) {
                Write-AppLog -Event 'CustomReminderDeleted' -Message ('批量删除：Id={0}' -f $id)
            }
            $list.ClearSelected()
            & $refreshList
            $batchDialog.Close()
        })

        $batchCancelBtn = New-Object AppNoFocusButton
        $batchCancelBtn.Text = '取消'
        $batchCancelBtn.Size = New-Object System.Drawing.Size(80, 32)
        $batchCancelBtn.Location = New-Object System.Drawing.Point(360, 370)
        $batchCancelBtn.BackColor = $script:Colors.Surface
        $batchCancelBtn.ForeColor = $script:Colors.Text
        $batchCancelBtn.FlatStyle = 'Flat'
        $batchCancelBtn.FlatAppearance.BorderColor = $script:Colors.Border
        $batchCancelBtn.FlatAppearance.BorderSize = 1
        $batchDialog.Controls.Add($batchCancelBtn)
        $batchCancelBtn.Add_Click({
            $batchDialog.Close()
        })

        $batchDialog.Add_Shown({
            param($sender, $e)
            Enable-WindowGlass -Form $sender
        })

        [void]$batchDialog.ShowDialog($dialog)
    })

    $closeBtn.Add_Click({
        $dialog.Close()
    })

    $dialog.Add_Shown({
        param($sender, $e)
        & $refreshList
        Enable-WindowGlass -Form $sender
        Start-FormFadeIn -Form $sender -TargetOpacity 0.98
    })

    [void]$dialog.ShowDialog($OwnerForm)
}

function Set-GradientPanel {
    param(
        [System.Windows.Forms.Control]$Control,
        [System.Drawing.Color]$LeftColor,
        [System.Drawing.Color]$RightColor
    )

    if ($null -eq $Control) {
        return
    }

    $Control.BackColor = $LeftColor
    $Control.Invalidate()
}

function Show-Toast {
    param(
        [string]$Message,
        [System.Drawing.Color]$Accent = $script:Colors.Green
    )

    $toast = New-Object System.Windows.Forms.Form
    $toast.StartPosition = 'CenterScreen'
    $toast.FormBorderStyle = 'FixedToolWindow'
    $toast.ShowInTaskbar = $false
    $toast.TopMost = $true
    $toast.BackColor = $script:Colors.Surface
    $toast.ClientSize = New-Object System.Drawing.Size(360, 128)
    $toast.Font = New-Object System.Drawing.Font('Segoe UI', 10)

    $edge = New-Object System.Windows.Forms.Panel
    $edge.Dock = 'Fill'
    $edge.BackColor = $script:Colors.Surface
    $edge.Padding = New-Object System.Windows.Forms.Padding(18, 18, 18, 16)
    $toast.Controls.Add($edge)

    $top = New-Object System.Windows.Forms.Panel
    $top.Dock = 'Top'
    $top.Height = 8
    $edge.Controls.Add($top)
    Set-GradientPanel -Control $top -LeftColor $Accent -RightColor $script:Colors.Purple

    $label = New-Object System.Windows.Forms.Label
    $label.Dock = 'Fill'
    $label.Text = $Message
    $label.ForeColor = $script:Colors.Text
    $label.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Regular)
    $label.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $label.Padding = New-Object System.Windows.Forms.Padding(8, 10, 8, 8)
    $edge.Controls.Add($label)

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 1500
    $toast.Tag = $timer
    $timer.Tag = $toast
    $timer.Add_Tick({
        param($sender, $e)
        $sender.Stop()
        $sender.Tag.Close()
    })

    $toast.Add_Shown({
        param($sender, $e)
        Enable-WindowGlass -Form $sender
        Start-FormFadeIn -Form $sender -TargetOpacity 0.96
        $sender.Tag.Start()
    })

    [void]$toast.Show()
}

function ConvertTo-XmlEscaped {
    param([string]$Text)

    if ([string]::IsNullOrEmpty($Text)) {
        return $Text
    }

    return $Text.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;').Replace("'", '&apos;')
}

function Show-WindowsToast {
    param(
        [string]$Title,
        [string]$Message,
        [string]$AppLogo = ''
    )

    try {
        # 加载 Windows Runtime 程序集
        [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
        [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom, ContentType = WindowsRuntime] | Out-Null

        # 转义 XML 特殊字符
        $escapedTitle = ConvertTo-XmlEscaped -Text $Title
        $escapedMessage = ConvertTo-XmlEscaped -Text $Message

        # 构建 Toast XML
        $toastXml = @"
<toast>
    <visual>
        <binding template="ToastGeneric">
            <text>$escapedTitle</text>
            <text>$escapedMessage</text>
        </binding>
    </visual>
    <audio src="ms-winsoundevent:Notification.Default"/>
</toast>
"@

        # 创建 XML 文档
        $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
        $xml.LoadXml($toastXml)

        # 获取 Toast Notifier
        # 使用 PowerShell 的 AppId（适用于通过 VBS 或直接启动的情况）
        $appId = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
        $toast = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($appId)

        # 创建并显示通知
        $notification = [Windows.UI.Notifications.ToastNotification]::new($xml)
        $toast.Show($notification)

        Write-AppLog -Event 'WindowsToastShown' -Message ('{0}: {1}' -f $Title, $Message)
        return $true
    }
    catch {
        Write-AppLog -Event 'WindowsToastFailed' -Message $_.Exception.Message -Level 'WARN'
        return $false
    }
}

function Update-MainStatus {
    if ($null -eq $script:MainForm -or $script:MainForm.IsDisposed) {
        return
    }

    if ($script:StatusLabel) {
        $script:StatusLabel.Text = ('当前模式：{0}' -f (Get-ModeLabel))
        $script:StatusLabel.Visible = $true
    }
    $script:DetailLabel.Text = Get-FocusDoNotDisturbText
    Update-DailyReminderRows

    if ($script:MainThemeControls -and $script:MainThemeControls.PSObject.Properties.Name -contains 'BtnPauseToday' -and $script:MainThemeControls.BtnPauseToday) {
        $script:MainThemeControls.BtnPauseToday.Text = if (Test-TodayPauseActive) { '恢复今日' } else { '今日暂停' }
    }

    if ($script:TrayIcon) {
        $script:TrayIcon.Text = Get-ThemeWindowTitle -Theme $script:Config.Preferences.Theme
        $script:TrayIcon.Icon = Get-AppIcon
    }

    if ($script:TrayPauseTodayItem) {
        $script:TrayPauseTodayItem.Text = if (Test-TodayPauseActive) { '恢复今日提醒' } else { '今日暂停提醒' }
    }
    if ($script:TrayNextReminderItem) {
        $script:TrayNextReminderItem.Text = Get-NextReminderInfo
    }
}

function Update-ClockDisplay {
    if ($null -eq $script:MainForm -or $script:MainForm.IsDisposed) {
        return
    }

    $now = [datetime]::Now
    if ($script:ClockLabel) {
        $script:ClockLabel.Text = $now.ToString('HH:mm:ss')
    }
    if ($script:ClockDateLabel) {
        $script:ClockDateLabel.Text = $now.ToString('yyyy-MM-dd dddd')
    }
}

function Set-Mode {
    param([ValidateSet('Company', 'Trip')]$Mode)

    $script:Config.Mode = $Mode
    Save-Config
    Update-MainStatus
    Apply-MainTheme
    Write-AppLog -Event 'ModeChanged' -Message ('当前模式：{0}' -f (Get-ModeLabel))

    if ($Mode -eq 'Trip') {
        Show-Toast -Message '已切换到出差中，所有提醒暂时屏蔽' -Accent $script:Colors.Orange
    }
    else {
        Show-Toast -Message '已切换到公司上班，未单独屏蔽的提醒会开启' -Accent $script:Colors.Blue
    }
}

function Show-MainWindow {
    if ($null -eq $script:MainForm -or $script:MainForm.IsDisposed) {
        return
    }

    if ($script:MainForm.WindowState -eq [System.Windows.Forms.FormWindowState]::Minimized) {
        $script:MainForm.WindowState = [System.Windows.Forms.FormWindowState]::Normal
    }

    if ($script:StickyForm -and -not $script:StickyForm.IsDisposed) { $script:StickyForm.Hide() }
    $script:MainForm.Show()
    Enable-WindowGlass -Form $script:MainForm
    $script:MainForm.BringToFront()
    $script:MainForm.Activate()
    [void][MealStickyForm]::SetForegroundWindow($script:MainForm.Handle)
}

function Get-NextDailyCandidateText {
    param([string]$Name)

    $item = $script:Config.DailyReminders.$Name
    if (-not [bool]$item.Enabled) {
        return '未开启'
    }

    if ($script:Config.Mode -eq 'Trip') {
        return '出差中，暂不触发'
    }

    try {
        $candidate = Get-ScheduledDateTime -TimeText $item.Time
        if ($candidate -le [datetime]::Now -or $item.LastFiredDate -eq ([datetime]::Now.ToString('yyyy-MM-dd'))) {
            $candidate = $candidate.AddDays(1)
        }
        return $candidate.ToString('yyyy-MM-dd HH:mm')
    }
    catch {
        return '时间格式异常'
    }
}

function Show-SingleReminderDialog {
    param([System.Windows.Forms.Form]$OwnerForm)

    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = '设置下次单次提醒时间'
    Set-FormThemeIdentity -Form $dialog -Suffix '设置下次单次提醒时间'
    $dialog.StartPosition = 'CenterScreen'
    $dialog.FormBorderStyle = 'FixedDialog'
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.ShowInTaskbar = $false
    $dialog.TopMost = $true
    $dialog.BackColor = $script:Colors.Surface
    $dialog.ClientSize = New-Object System.Drawing.Size(480, 308)
    $dialog.Font = New-Object System.Drawing.Font('Segoe UI', 10)

    $header = New-Object System.Windows.Forms.Panel
    $header.Dock = 'Top'
    $header.Height = 8
    $dialog.Controls.Add($header)
    Set-GradientPanel -Control $header -LeftColor $script:Colors.Blue -RightColor $script:Colors.Purple

    $title = New-Object System.Windows.Forms.Label
    $title.AutoSize = $false
    $title.Text = '请选择下次单次提醒时间'
    $title.Location = New-Object System.Drawing.Point(24, 24)
    $title.Size = New-Object System.Drawing.Size(380, 32)
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
    $title.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($title)

    $hint = New-Object System.Windows.Forms.Label
    $hint.AutoSize = $false
    $hint.Text = '顺延模式下 0时1分 表示 1 分钟后；固定时刻模式下按当天时刻计算。'
    $hint.Location = New-Object System.Drawing.Point(24, 58)
    $hint.Size = New-Object System.Drawing.Size(380, 24)
    $hint.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($hint)

    $modeLabel = New-Object System.Windows.Forms.Label
    $modeLabel.AutoSize = $true
    $modeLabel.Text = '计算方式'
    $modeLabel.Location = New-Object System.Drawing.Point(24, 92)
    $modeLabel.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($modeLabel)

    $modeBox = New-Object System.Windows.Forms.ComboBox
    $modeBox.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
    $modeBox.Location = New-Object System.Drawing.Point(102, 88)
    $modeBox.Size = New-Object System.Drawing.Size(180, 30)
    [void]$modeBox.Items.Add('按当前时间顺延')
    [void]$modeBox.Items.Add('按固定时刻')
    $modeBox.SelectedIndex = if ((Get-SingleReminderScheduleMode -Value $script:Config.SingleReminder.ScheduleMode) -eq 'ClockTime') { 1 } else { 0 }
    $dialog.Controls.Add($modeBox)

    $hourLabel = New-Object System.Windows.Forms.Label
    $hourLabel.AutoSize = $true
    $hourLabel.Text = '小时'
    $hourLabel.Location = New-Object System.Drawing.Point(24, 132)
    $hourLabel.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($hourLabel)

    $hourBox = New-Object System.Windows.Forms.NumericUpDown
    $hourBox.Location = New-Object System.Drawing.Point(74, 128)
    $hourBox.Size = New-Object System.Drawing.Size(90, 30)
    $hourBox.Minimum = 0
    $hourBox.Maximum = 23
    $hourBox.TextAlign = [System.Windows.Forms.HorizontalAlignment]::Center
    $hourBox.Value = [datetime]::Now.Hour
    $dialog.Controls.Add($hourBox)

    $minuteLabel = New-Object System.Windows.Forms.Label
    $minuteLabel.AutoSize = $true
    $minuteLabel.Text = '分钟'
    $minuteLabel.Location = New-Object System.Drawing.Point(184, 132)
    $minuteLabel.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($minuteLabel)

    $minuteBox = New-Object System.Windows.Forms.NumericUpDown
    $minuteBox.Location = New-Object System.Drawing.Point(234, 128)
    $minuteBox.Size = New-Object System.Drawing.Size(90, 30)
    $minuteBox.Minimum = 0
    $minuteBox.Maximum = 59
    $minuteBox.TextAlign = [System.Windows.Forms.HorizontalAlignment]::Center
    $minuteBox.Value = [datetime]::Now.Minute
    $dialog.Controls.Add($minuteBox)

    if ($modeBox.SelectedIndex -eq 0) {
        $hourBox.Value = 0
        $minuteBox.Value = 1
        $hourLabel.Text = '延后小时'
        $minuteLabel.Text = '延后分钟'
    }

    $note = New-Object System.Windows.Forms.Label
    $note.AutoSize = $false
    $note.Text = '顺延模式下表示延后多久；固定时刻模式下表示几点几分。'
    $note.Location = New-Object System.Drawing.Point(24, 164)
    $note.Size = New-Object System.Drawing.Size(320, 22)
    $note.ForeColor = $script:Colors.Muted
    $dialog.Controls.Add($note)

    $preview = New-Object System.Windows.Forms.Label
    $preview.AutoSize = $false
    $preview.Location = New-Object System.Drawing.Point(24, 188)
    $preview.Size = New-Object System.Drawing.Size(420, 24)
    $preview.ForeColor = $script:Colors.Blue
    $dialog.Controls.Add($preview)

    $error = New-Object System.Windows.Forms.Label
    $error.AutoSize = $false
    $error.Text = ''
    $error.Location = New-Object System.Drawing.Point(24, 214)
    $error.Size = New-Object System.Drawing.Size(420, 24)
    $error.ForeColor = [System.Drawing.Color]::FromArgb(220, 38, 38)
    $dialog.Controls.Add($error)

    $setBtn = New-Object AppNoFocusButton
    $setBtn.Text = '设置'
    $setBtn.Size = New-Object System.Drawing.Size(110, 38)
    $setBtn.Location = New-Object System.Drawing.Point(248, 238)
    $setBtn.BackColor = $script:Colors.Blue
    $setBtn.ForeColor = [System.Drawing.Color]::White
    $setBtn.FlatStyle = 'Flat'
    $setBtn.FlatAppearance.BorderSize = 0
    $dialog.Controls.Add($setBtn)

    $cancel = New-Object AppNoFocusButton
    $cancel.Text = '取消'
    $cancel.Size = New-Object System.Drawing.Size(110, 38)
    $cancel.Location = New-Object System.Drawing.Point(364, 238)
    $cancel.BackColor = $script:Colors.Surface
    $cancel.ForeColor = $script:Colors.Text
    $cancel.FlatStyle = 'Flat'
    $cancel.FlatAppearance.BorderColor = $script:Colors.Border
    $cancel.FlatAppearance.BorderSize = 1
    $dialog.Controls.Add($cancel)

    $updatePreview = {
        $now = [datetime]::Now
        $scheduleMode = if ($modeBox.SelectedIndex -eq 1) { 'ClockTime' } else { 'Relative' }
        $candidate = Get-SingleReminderCandidate -Hour ([int]$hourBox.Value) -Minute ([int]$minuteBox.Value) -ScheduleMode $scheduleMode -BaseNow $now
        $preview.Text = '预览：' + (Format-SingleReminderDisplay -At $candidate)
    }

    $modeBox.Add_SelectedIndexChanged({
        param($sender, $e)
        if ($sender.SelectedIndex -eq 0) {
            $hourLabel.Text = '延后小时'
            $minuteLabel.Text = '延后分钟'
            $hourBox.Value = 0
            $minuteBox.Value = 1
        }
        else {
            $hourLabel.Text = '小时'
            $minuteLabel.Text = '分钟'
            $hourBox.Value = [datetime]::Now.Hour
            $minuteBox.Value = [datetime]::Now.Minute
        }
        & $updatePreview
    })

    $hourBox.Add_ValueChanged({
        param($sender, $e)
        & $updatePreview
    })

    $minuteBox.Add_ValueChanged({
        param($sender, $e)
        & $updatePreview
    })

    $setBtn.Add_Click({
        param($sender, $e)
        $h = [int]$hourBox.Value
        $m = [int]$minuteBox.Value
        $now = [datetime]::Now
        $scheduleMode = if ($modeBox.SelectedIndex -eq 1) { 'ClockTime' } else { 'Relative' }
        $candidate = Get-SingleReminderCandidate -Hour $h -Minute $m -ScheduleMode $scheduleMode -BaseNow $now

        $script:Config.SingleReminder.Enabled = $true
        $script:Config.SingleReminder.At = $candidate.ToString('o')
        $script:Config.SingleReminder.Triggered = $false
        $script:Config.SingleReminder.ScheduleMode = $scheduleMode
        Save-Config
        Write-AppLog -Event 'SingleReminderSet' -Message ('单次提醒设置为 {0}' -f (Format-SingleReminderDisplay -At $candidate))
        $dialog.Tag = $candidate
        $dialog.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dialog.Close()
    })

    $dialog.Add_Shown({
        param($sender, $e)
        Enable-WindowGlass -Form $sender
        Start-FormFadeIn -Form $sender -TargetOpacity 0.98
        & $updatePreview
    })

    $cancel.Add_Click({
        param($sender, $e)
        $dialog.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $dialog.Close()
    })

    $result = $dialog.ShowDialog($OwnerForm)
    if ($result -eq [System.Windows.Forms.DialogResult]::OK) {
        $when = [datetime]$dialog.Tag
        Show-Toast -Message ('设置成功：{0}' -f (Format-SingleReminderDisplay -At $when)) -Accent $script:Colors.Green
        Update-MainStatus
    }
}

function Get-StickyItemOrder {
    $items = @($script:Config.Preferences.StickyNote.Items)
    foreach ($priority in 'High', 'Normal', 'Low') {
        foreach ($item in $items) {
            if ($null -ne $item -and $item.Priority -eq $priority) { $item }
        }
    }
}

function Show-StickyItemDialog {
    param([string]$ItemId = '')
    $existing = $null
    foreach ($item in @($script:Config.Preferences.StickyNote.Items)) {
        if ($null -ne $item -and $item.Id -eq $ItemId) { $existing = $item; break }
    }
    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = if ($existing) { '编辑事项' } else { '新增事项' }
    $dialog.StartPosition = 'CenterParent'
    $dialog.FormBorderStyle = 'FixedDialog'
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.ShowInTaskbar = $false
    $dialog.TopMost = $true
    $dialog.ClientSize = New-Object System.Drawing.Size(380, 246)
    $dialog.BackColor = [System.Drawing.Color]::FromArgb(255, 247, 244)
    $dialog.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 10)
    $label = New-Object System.Windows.Forms.Label
    $label.Text = '事项内容'
    $label.Location = New-Object System.Drawing.Point(18, 16)
    $label.AutoSize = $true
    $dialog.Controls.Add($label)
    $inputBox = New-Object System.Windows.Forms.TextBox
    $inputBox.Multiline = $true
    $inputBox.ScrollBars = 'Vertical'
    $inputBox.Location = New-Object System.Drawing.Point(20, 44)
    $inputBox.Size = New-Object System.Drawing.Size(340, 94)
    $inputBox.Text = if ($existing) { $existing.Text } else { '' }
    $dialog.Controls.Add($inputBox)
    $priorityLabel = New-Object System.Windows.Forms.Label
    $priorityLabel.Text = '重要程度'
    $priorityLabel.Location = New-Object System.Drawing.Point(18, 156)
    $priorityLabel.AutoSize = $true
    $dialog.Controls.Add($priorityLabel)
    $priorityBox = New-Object System.Windows.Forms.ComboBox
    $priorityBox.DropDownStyle = 'DropDownList'
    $priorityBox.Location = New-Object System.Drawing.Point(105, 151)
    $priorityBox.Size = New-Object System.Drawing.Size(150, 30)
    [void]$priorityBox.Items.AddRange(@('重要', '普通', '不紧急'))
    $priorityBox.SelectedIndex = if ($existing -and $existing.Priority -eq 'High') { 0 } elseif ($existing -and $existing.Priority -eq 'Low') { 2 } else { 1 }
    $dialog.Controls.Add($priorityBox)
    $save = New-Object System.Windows.Forms.Button
    $save.Text = '保存'
    $save.Location = New-Object System.Drawing.Point(276, 198)
    $save.Size = New-Object System.Drawing.Size(84, 32)
    $save.FlatStyle = 'Flat'
    $save.FlatAppearance.BorderSize = 0
    $save.BackColor = [System.Drawing.Color]::FromArgb(158, 104, 160)
    $save.ForeColor = [System.Drawing.Color]::White
    $save.Add_Click({
        if ([string]::IsNullOrWhiteSpace($inputBox.Text)) {
            [void][System.Windows.Forms.MessageBox]::Show($dialog, '请填写事项内容。', '便利贴')
            return
        }
        $dialog.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dialog.Close()
    })
    $dialog.Controls.Add($save)
    if ($existing) {
        $delete = New-Object System.Windows.Forms.Button
        $delete.Text = '删除'
        $delete.Location = New-Object System.Drawing.Point(20, 198)
        $delete.Size = New-Object System.Drawing.Size(84, 32)
        $delete.FlatStyle = 'Flat'
        $delete.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(223, 184, 196)
        $delete.BackColor = [System.Drawing.Color]::FromArgb(255, 241, 242)
        $delete.ForeColor = [System.Drawing.Color]::FromArgb(152, 74, 94)
        $delete.Add_Click({ $dialog.DialogResult = [System.Windows.Forms.DialogResult]::Abort; $dialog.Close() })
        $dialog.Controls.Add($delete)
    }
    $result = $dialog.ShowDialog($script:StickyForm)
    if ($result -eq [System.Windows.Forms.DialogResult]::OK) {
        $priority = @('High', 'Normal', 'Low')[$priorityBox.SelectedIndex]
        if ($existing) {
            $existing.Text = $inputBox.Text.Trim()
            $existing.Priority = $priority
        } else {
            $script:Config.Preferences.StickyNote.Items = @($script:Config.Preferences.StickyNote.Items) + @([pscustomobject]@{ Id = [guid]::NewGuid().ToString('N'); Text = $inputBox.Text.Trim(); Priority = $priority })
        }
        Save-Config
        Update-StickyList
    } elseif ($result -eq [System.Windows.Forms.DialogResult]::Abort -and $existing) {
        $script:Config.Preferences.StickyNote.Items = @($script:Config.Preferences.StickyNote.Items | Where-Object { $_.Id -ne $ItemId })
        Save-Config
        Update-StickyList
    }
    $dialog.Dispose()
}

function Update-StickyList {
    if (-not $script:StickyForm -or $script:StickyForm.IsDisposed) { return }
    $list = $script:StickyForm.Tag.List
    $list.SuspendLayout()
    try {
        while ($list.Controls.Count -gt 0) { $c = $list.Controls[0]; $list.Controls.RemoveAt(0); $c.Dispose() }
        $width = [Math]::Max(150, $script:StickyForm.Tag.Viewport.ClientSize.Width - 14)
        $items = @(Get-StickyItemOrder)
        if ($items.Count -eq 0) {
            $empty = New-Object System.Windows.Forms.Label
            $empty.Text = '点右上角 + 添加事项'
            $empty.ForeColor = [System.Drawing.Color]::FromArgb(132, 105, 133)
            $empty.BackColor = [System.Drawing.Color]::Transparent
            $empty.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)
            $empty.Size = New-Object System.Drawing.Size($width, 42)
            $empty.TextAlign = 'MiddleCenter'
            $list.Controls.Add($empty)
        }
        foreach ($item in $items) {
            $card = New-Object System.Windows.Forms.Panel
            $card.Width = $width
            $card.Margin = New-Object System.Windows.Forms.Padding(0, 0, 0, 7)
            $card.BackColor = [System.Drawing.Color]::FromArgb(255, 250, 246)
            $card.Cursor = [System.Windows.Forms.Cursors]::Hand
            $card.Tag = $item.Id
            $badge = New-Object System.Windows.Forms.Label
            $badge.Text = switch ($item.Priority) { 'High' { '重要' } 'Low' { '不紧急' } default { '普通' } }
            $badge.ForeColor = switch ($item.Priority) { 'High' { [System.Drawing.Color]::FromArgb(175, 75, 93) } 'Low' { [System.Drawing.Color]::FromArgb(88, 122, 151) } default { [System.Drawing.Color]::FromArgb(128, 92, 149) } }
            $badge.BackColor = switch ($item.Priority) { 'High' { [System.Drawing.Color]::FromArgb(255, 226, 229) } 'Low' { [System.Drawing.Color]::FromArgb(224, 238, 249) } default { [System.Drawing.Color]::FromArgb(237, 225, 247) } }
            $badge.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 8)
            $badge.TextAlign = 'MiddleCenter'
            $badge.Location = New-Object System.Drawing.Point(8, 9)
            $badge.Size = New-Object System.Drawing.Size(54, 23)
            $badge.Cursor = [System.Windows.Forms.Cursors]::Hand
            $badge.Tag = $item.Id
            $body = New-Object System.Windows.Forms.Label
            $body.Name = 'StickyItemBody'
            $body.Text = [string]$item.Text
            $body.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)
            $body.ForeColor = [System.Drawing.Color]::FromArgb(76, 58, 85)
            $body.BackColor = [System.Drawing.Color]::Transparent
            $body.Location = New-Object System.Drawing.Point(70, 10)
            $bodyWidth = [Math]::Max(60, $width - 80)
            $measure = [System.Windows.Forms.TextRenderer]::MeasureText($body.Text, $body.Font, (New-Object System.Drawing.Size($bodyWidth, 10000)), [System.Windows.Forms.TextFormatFlags]::WordBreak)
            $body.Size = New-Object System.Drawing.Size($bodyWidth, [Math]::Max(23, $measure.Height))
            $body.Cursor = [System.Windows.Forms.Cursors]::Hand
            $body.Tag = $item.Id
            $card.Height = [Math]::Max(42, $body.Height + 20)
            $click = { param($sender, $e) Show-StickyItemDialog -ItemId ([string]$sender.Tag) }
            $card.Add_Click($click); $badge.Add_Click($click); $body.Add_Click($click)
            $card.Controls.Add($badge); $card.Controls.Add($body); $list.Controls.Add($card)
        }
        $height = 0
        foreach ($control in $list.Controls) { $height += $control.Height + $control.Margin.Vertical }
        if ($list.Controls.Count -gt 0) { $height -= $list.Controls[$list.Controls.Count - 1].Margin.Bottom }
        $script:StickyForm.Tag.Viewport.ContentHeight = $height
    } finally { $list.ResumeLayout() }
}

function Resize-StickyList {
    if (-not $script:StickyForm -or $script:StickyForm.IsDisposed) { return }
    $list = $script:StickyForm.Tag.List
    $width = [Math]::Max(150, $script:StickyForm.Tag.Viewport.ClientSize.Width - 14)
    $list.SuspendLayout()
    try {
        $height = 0
        foreach ($control in $list.Controls) {
            $control.Width = $width
            if ($control -is [System.Windows.Forms.Panel]) {
                $body = $control.Controls['StickyItemBody']
                if ($body) {
                    $bodyWidth = [Math]::Max(60, $width - 80)
                    $measure = [System.Windows.Forms.TextRenderer]::MeasureText($body.Text, $body.Font, (New-Object System.Drawing.Size($bodyWidth, 10000)), [System.Windows.Forms.TextFormatFlags]::WordBreak)
                    $body.Size = New-Object System.Drawing.Size($bodyWidth, [Math]::Max(23, $measure.Height))
                    $control.Height = [Math]::Max(42, $body.Height + 20)
                }
            }
            $height += $control.Height + $control.Margin.Vertical
        }
        if ($list.Controls.Count -gt 0) { $height -= $list.Controls[$list.Controls.Count - 1].Margin.Bottom }
        $script:StickyForm.Tag.Viewport.ContentHeight = $height
    } finally { $list.ResumeLayout() }
}

function Set-StickyEnabled {
    param([bool]$Enabled)
    $script:Config.Preferences.StickyNote.Enabled = $Enabled
    if ($script:StickyTrayItem) { $script:StickyTrayItem.Checked = $Enabled }
    if (-not $Enabled -and $script:StickyForm -and -not $script:StickyForm.IsDisposed) { $script:StickyForm.Hide() }
    elseif ($Enabled -and $script:MainForm -and -not $script:MainForm.Visible) { Show-StickyNote }
}

function Show-StickyNote {
    if (-not $script:Config.Preferences.StickyNote.Enabled) { return }
    if ($null -eq $script:StickyForm -or $script:StickyForm.IsDisposed) {
        $note = $script:Config.Preferences.StickyNote
        $sticky = New-Object MealStickyForm
        $sticky.Text = '便利贴'
        $sticky.ShowInTaskbar = $false
        $sticky.TopMost = [bool]$note.TopMost
        $sticky.MinimumSize = New-Object System.Drawing.Size(220, 180)
        $sticky.Size = New-Object System.Drawing.Size([int]$note.Width, [int]$note.Height)
        $sticky.StartPosition = 'Manual'
        $area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
        $point = New-Object System.Drawing.Point(($area.Right - $sticky.Width - 16), ($area.Top + 16))
        if ($null -ne $note.X -and $null -ne $note.Y) {
            $saved = New-Object System.Drawing.Rectangle([int]$note.X, [int]$note.Y, $sticky.Width, $sticky.Height)
            foreach ($screen in [System.Windows.Forms.Screen]::AllScreens) {
                $intersection = [System.Drawing.Rectangle]::Intersect($saved, $screen.WorkingArea)
                if ($intersection.Width -ge 100 -and $intersection.Height -ge 80) { $point = New-Object System.Drawing.Point([int]$note.X, [int]$note.Y); break }
            }
        }
        $sticky.Location = $point
        $heading = New-Object System.Windows.Forms.Label
        $heading.Text = '✦ 便利贴'
        $heading.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 12, [System.Drawing.FontStyle]::Bold)
        $heading.ForeColor = [System.Drawing.Color]::FromArgb(89, 61, 109)
        $heading.BackColor = [System.Drawing.Color]::Transparent
        $heading.Location = New-Object System.Drawing.Point(16, 11)
        $heading.Size = New-Object System.Drawing.Size(92, 30)
        $heading.TextAlign = 'MiddleLeft'
        $heading.Cursor = [System.Windows.Forms.Cursors]::SizeAll
        $heading.Add_MouseDown({ param($sender, $e) if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { $sender.FindForm().BeginDrag() } })
        $sticky.Controls.Add($heading)
        $tip = New-Object System.Windows.Forms.ToolTip
        $cloud = New-Object StickyCloudButton
        $cloud.Size = New-Object System.Drawing.Size(30, 30)
        $cloud.Location = New-Object System.Drawing.Point(108, 11)
        $cloud.Pinned = [bool]$note.TopMost
        $tip.SetToolTip($cloud, '云朵：切换窗口置顶')
        $cloud.Add_Click({ param($sender, $e)
            $sender.Pinned = -not $sender.Pinned
            $script:Config.Preferences.StickyNote.TopMost = [bool]$sender.Pinned
            $sender.FindForm().TopMost = [bool]$sender.Pinned
            if (-not $sender.Pinned) { $sender.FindForm().SendToBack() }
            $sender.Invalidate()
            Save-Config
        })
        $sticky.Controls.Add($cloud)
        $add = New-Object System.Windows.Forms.Label
        $add.Text = '+'
        $add.TextAlign = 'MiddleCenter'
        $add.Font = New-Object System.Drawing.Font('Segoe UI', 19)
        $add.ForeColor = [System.Drawing.Color]::FromArgb(125, 76, 133)
        $add.BackColor = [System.Drawing.Color]::Transparent
        $add.Cursor = [System.Windows.Forms.Cursors]::Hand
        $add.Size = New-Object System.Drawing.Size(31, 33)
        $add.Location = New-Object System.Drawing.Point(($sticky.ClientSize.Width - 81), 4)
        $add.Anchor = 'Top, Right'
        $tip.SetToolTip($add, '新增事项')
        $add.Add_Click({ Show-StickyItemDialog })
        $sticky.Controls.Add($add)
        $open = New-Object System.Windows.Forms.PictureBox
        $open.Size = New-Object System.Drawing.Size(30, 30)
        $open.Location = New-Object System.Drawing.Point(($sticky.ClientSize.Width - 43), 11)
        $open.Anchor = 'Top, Right'
        $open.BackColor = [System.Drawing.Color]::Transparent
        $open.SizeMode = 'Zoom'
        $open.Cursor = [System.Windows.Forms.Cursors]::Hand
        $iconPath = Join-Path $script:BaseDir 'assets\icons\sticky-open-small.png'
        if (Test-Path -LiteralPath $iconPath) { $open.Image = [System.Drawing.Image]::FromFile($iconPath) }
        $tip.SetToolTip($open, '打开主界面')
        $open.Add_Click({ Show-MainWindow })
        $sticky.Controls.Add($open)
        $viewport = New-Object StickyTaskViewport
        $viewport.Location = New-Object System.Drawing.Point(14, 53)
        $viewport.Size = New-Object System.Drawing.Size(($sticky.ClientSize.Width - 28), ($sticky.ClientSize.Height - 66))
        $viewport.Anchor = 'Top, Bottom, Left, Right'
        $sticky.Controls.Add($viewport)
        $list = $viewport.Content
        $sticky.Tag = [pscustomobject]@{ List = $list; Viewport = $viewport; Tooltip = $tip; Open = $open }
        $sticky.Add_ResizeEnd({ param($sender, $e)
            $widthChanged = $sender.Width -ne [int]$script:Config.Preferences.StickyNote.Width
            $script:Config.Preferences.StickyNote.X = $sender.Left
            $script:Config.Preferences.StickyNote.Y = $sender.Top
            $script:Config.Preferences.StickyNote.Width = $sender.Width
            $script:Config.Preferences.StickyNote.Height = $sender.Height
            if ($widthChanged) { Resize-StickyList }
            Save-Config
        })
        $script:StickyForm = $sticky
        Update-StickyList
    }
    $script:StickyForm.Show()
    $script:StickyForm.BringToFront()
}


function Show-SettingsDialog {
    param([System.Windows.Forms.Form]$OwnerForm)

    $dialog = New-Object System.Windows.Forms.Form
    $dialog.Text = '设置'
    Set-FormThemeIdentity -Form $dialog -Suffix '设置'
    $dialog.StartPosition = 'CenterScreen'
    $dialog.FormBorderStyle = 'FixedDialog'
    $dialog.MaximizeBox = $false
    $dialog.MinimizeBox = $false
    $dialog.ShowInTaskbar = $false
    $dialog.TopMost = $true
    $dialog.BackColor = $script:Colors.Surface
    $dialog.ClientSize = New-Object System.Drawing.Size(580, 570)
    $dialog.Font = New-Object System.Drawing.Font('Segoe UI', 10)

    $header = New-Object System.Windows.Forms.Panel
    $header.Dock = 'Top'
    $header.Height = 8
    $dialog.Controls.Add($header)
    Set-GradientPanel -Control $header -LeftColor $script:Colors.Blue -RightColor $script:Colors.Purple

    $title = New-Object System.Windows.Forms.Label
    $title.Text = '设置'
    $title.AutoSize = $true
    $title.Location = New-Object System.Drawing.Point(24, 28)
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 18, [System.Drawing.FontStyle]::Bold)
    $title.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($title)

    $autoStart = New-Object System.Windows.Forms.CheckBox
    $autoStart.Text = '开机自动启动'
    $autoStart.AutoSize = $true
    $autoStart.Location = New-Object System.Drawing.Point(28, 78)
    $autoStart.BackColor = $script:Colors.Surface
    $autoStart.ForeColor = $script:Colors.Text
    $autoStart.Checked = Test-AutoStartEnabled
    $dialog.Controls.Add($autoStart)

    $autoHint = New-Object System.Windows.Forms.Label
    $autoHint.Text = '使用当前用户的启动项，不需要管理员权限。'
    $autoHint.AutoSize = $true
    $autoHint.Location = New-Object System.Drawing.Point(48, 104)
    $autoHint.ForeColor = $script:Colors.Muted
    $autoHint.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Regular)
    $dialog.Controls.Add($autoHint)

    $modeLabel = New-Object System.Windows.Forms.Label
    $modeLabel.Text = '当前状态'
    $modeLabel.AutoSize = $true
    $modeLabel.Location = New-Object System.Drawing.Point(300, 78)
    $modeLabel.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($modeLabel)

    $modeCompany = New-Object System.Windows.Forms.RadioButton
    $modeCompany.Text = '公司上班'
    $modeCompany.AutoSize = $true
    $modeCompany.Location = New-Object System.Drawing.Point(382, 76)
    $modeCompany.BackColor = $script:Colors.Surface
    $modeCompany.ForeColor = $script:Colors.Text
    $modeCompany.Checked = ($script:Config.Mode -ne 'Trip')
    $dialog.Controls.Add($modeCompany)

    $modeTrip = New-Object System.Windows.Forms.RadioButton
    $modeTrip.Text = '出差中'
    $modeTrip.AutoSize = $true
    $modeTrip.Location = New-Object System.Drawing.Point(472, 76)
    $modeTrip.BackColor = $script:Colors.Surface
    $modeTrip.ForeColor = $script:Colors.Text
    $modeTrip.Checked = ($script:Config.Mode -eq 'Trip')
    $dialog.Controls.Add($modeTrip)

    $themeLabel = New-Object System.Windows.Forms.Label
    $themeLabel.Text = '界面模式'
    $themeLabel.AutoSize = $true
    $themeLabel.Location = New-Object System.Drawing.Point(28, 142)
    $themeLabel.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($themeLabel)

    $themeBox = New-Object System.Windows.Forms.ComboBox
    $themeBox.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
    $themeBox.Location = New-Object System.Drawing.Point(110, 138)
    $themeBox.Size = New-Object System.Drawing.Size(160, 30)
    [void]$themeBox.Items.Add('浅色模式')
    [void]$themeBox.Items.Add('深色模式')
    [void]$themeBox.Items.Add('库洛米主题')
    [void]$themeBox.Items.Add('皮卡丘主题')
    [void]$themeBox.Items.Add('线条小狗主题')
    [void]$themeBox.Items.Add('猪猪侠主题')
    $themeBox.SelectedIndex = Get-ThemeIndex -Value $script:Config.Preferences.Theme
    $dialog.Controls.Add($themeBox)

    $themePreview = New-Object System.Windows.Forms.PictureBox
    $themePreview.Location = New-Object System.Drawing.Point(292, 124)
    $themePreview.Size = New-Object System.Drawing.Size(54, 54)
    $themePreview.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
    $themePreview.BackColor = Get-ThemeImageBackColor -Theme $script:Config.Preferences.Theme
    $themePreview.BorderStyle = [System.Windows.Forms.BorderStyle]::None
    $dialog.Controls.Add($themePreview)

    $updateThemePreview = {
        $previewTheme = Get-ThemeFromIndex -Index $themeBox.SelectedIndex
        $image = Get-ThemeImage -Theme $previewTheme -Kind 'badge'
        if ($null -eq $image) {
            $themePreview.Image = $null
            $themePreview.Visible = $false
            return
        }

        $themePreview.Image = $image
        $themePreview.BackColor = Get-ThemeImageBackColor -Theme $previewTheme
        $themePreview.Visible = $true
    }
    & $updateThemePreview
    $themeBox.Add_SelectedIndexChanged({
        & $updateThemePreview
        if ($iconBox.SelectedIndex -eq 0) {
            & $updateIconPreview
        }
    })

    $iconLabel = New-Object System.Windows.Forms.Label
    $iconLabel.Text = '软件图标'
    $iconLabel.AutoSize = $true
    $iconLabel.Location = New-Object System.Drawing.Point(28, 184)
    $iconLabel.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($iconLabel)

    $iconBox = New-Object System.Windows.Forms.ComboBox
    $iconBox.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
    $iconBox.Location = New-Object System.Drawing.Point(110, 180)
    $iconBox.Size = New-Object System.Drawing.Size(180, 30)
    [void]$iconBox.Items.Add('跟随界面主题')
    foreach ($item in (Get-BuiltInIconDefinitions)) {
        [void]$iconBox.Items.Add($item.Display)
    }
    [void]$iconBox.Items.Add('自定义图标')
    $iconPreference = Get-AppIconPreference
    $customIconPath = $iconPreference.CustomPath
    $dialog.Tag = [pscustomobject]@{
        FocusDelayMinutes = 0
        CustomIconPath = $customIconPath
    }
    if ($iconPreference.Mode -eq 'BuiltIn') {
        $builtInIndex = 0
        $defs = @(Get-BuiltInIconDefinitions)
        for ($i = 0; $i -lt $defs.Count; $i++) {
            if ($defs[$i].Key -eq $iconPreference.BuiltIn) {
                $builtInIndex = $i + 1
                break
            }
        }
        $iconBox.SelectedIndex = $builtInIndex
    }
    elseif ($iconPreference.Mode -eq 'Custom') {
        $iconBox.SelectedIndex = $iconBox.Items.Count - 1
    }
    else {
        $iconBox.SelectedIndex = 0
    }
    $dialog.Controls.Add($iconBox)

    $iconPreview = New-Object System.Windows.Forms.PictureBox
    $iconPreview.Location = New-Object System.Drawing.Point(306, 176)
    $iconPreview.Size = New-Object System.Drawing.Size(42, 42)
    $iconPreview.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
    $iconPreview.BackColor = $script:Colors.Surface
    $dialog.Controls.Add($iconPreview)

    $browseIcon = New-Object AppNoFocusButton
    $browseIcon.Text = '选择'
    $browseIcon.Size = New-Object System.Drawing.Size(72, 30)
    $browseIcon.Location = New-Object System.Drawing.Point(366, 180)
    $browseIcon.BackColor = $script:Colors.Surface
    $browseIcon.ForeColor = $script:Colors.Text
    $browseIcon.FlatStyle = 'Flat'
    $browseIcon.FlatAppearance.BorderColor = $script:Colors.Border
    $browseIcon.FlatAppearance.BorderSize = 1
    $dialog.Controls.Add($browseIcon)

    $iconHint = New-Object System.Windows.Forms.Label
    $iconHint.AutoSize = $false
    $iconHint.Location = New-Object System.Drawing.Point(110, 230)
    $iconHint.Size = New-Object System.Drawing.Size(390, 20)
    $iconHint.ForeColor = $script:Colors.Muted
    $iconHint.Font = New-Object System.Drawing.Font('Segoe UI', 8.5, [System.Drawing.FontStyle]::Regular)
    $dialog.Controls.Add($iconHint)

    $updateIconPreview = {
        $previewIcon = $null
        $selected = [int]$iconBox.SelectedIndex
        $defs = @(Get-BuiltInIconDefinitions)
        if ($selected -eq 0) {
            $previewTheme = Get-ThemeFromIndex -Index $themeBox.SelectedIndex
            $previewIcon = Get-ThemeIcon -Theme $previewTheme
            $iconHint.Text = '切换界面主题时，窗口和托盘图标会自动跟随。'
            $browseIcon.Enabled = $false
        }
        elseif ($selected -ge 1 -and $selected -le $defs.Count) {
            $key = $defs[$selected - 1].Key
            $path = Get-BuiltInIconPath -Key $key
            $previewIcon = Get-IconFromFile -Path $path -CacheKey ('builtin-preview:{0}' -f $key)
            $iconHint.Text = '使用软件自带图标，不随主题自动改变。'
            $browseIcon.Enabled = $false
        }
        else {
            $customPath = [string]$dialog.Tag.CustomIconPath
            $previewIcon = Get-IconFromFile -Path $customPath -CacheKey ('custom-preview:{0}' -f $customPath)
            $iconHint.Text = if ([string]::IsNullOrWhiteSpace($customPath)) { '选择一个 .ico 或 .png 文件。' } else { $customPath }
            $browseIcon.Enabled = $true
        }

        if ($previewIcon) {
            $oldPreview = $iconPreview.Image
            $iconPreview.Image = New-BitmapFromIcon -Icon $previewIcon -Size 42
            if ($oldPreview) {
                $oldPreview.Dispose()
            }
            $iconPreview.Visible = $true
        }
        else {
            $iconPreview.Image = $null
            $iconPreview.Visible = $false
        }
    }
    $iconBox.Add_SelectedIndexChanged({
        & $updateIconPreview
    })
    $browseIcon.Add_Click({
        param($sender, $e)
        $picker = New-Object System.Windows.Forms.OpenFileDialog
        $picker.Title = '选择软件图标'
        $picker.Filter = '图标或图片 (*.ico;*.png)|*.ico;*.png|所有文件 (*.*)|*.*'
        $picker.Multiselect = $false
        $existingCustomPath = [string]$sender.FindForm().Tag.CustomIconPath
        if (-not [string]::IsNullOrWhiteSpace($existingCustomPath) -and (Test-Path -LiteralPath $existingCustomPath -PathType Leaf)) {
            $picker.InitialDirectory = Split-Path -Parent $existingCustomPath
        }
        else {
            $picker.InitialDirectory = [Environment]::GetFolderPath([Environment+SpecialFolder]::MyPictures)
        }

        if ($picker.ShowDialog($sender.FindForm()) -eq [System.Windows.Forms.DialogResult]::OK) {
            $script:ThemeIcons.Clear()
            $sender.FindForm().Tag.CustomIconPath = $picker.FileName
            & $updateIconPreview
        }
        $picker.Dispose()
    })
    & $updateIconPreview

    $soundEnabled = New-Object System.Windows.Forms.CheckBox
    $soundEnabled.Text = '弹窗播放声音'
    $soundEnabled.AutoSize = $true
    $soundEnabled.Location = New-Object System.Drawing.Point(28, 260)
    $soundEnabled.BackColor = $script:Colors.Surface
    $soundEnabled.ForeColor = $script:Colors.Text
    $soundEnabled.Checked = [bool]$script:Config.Preferences.SoundEnabled
    $dialog.Controls.Add($soundEnabled)

    $strongPopup = New-Object System.Windows.Forms.CheckBox
    $strongPopup.Text = '饭点强提醒'
    $strongPopup.AutoSize = $true
    $strongPopup.Location = New-Object System.Drawing.Point(164, 260)
    $strongPopup.BackColor = $script:Colors.Surface
    $strongPopup.ForeColor = $script:Colors.Text
    $strongPopup.Checked = [bool]$script:Config.Preferences.StrongPopup
    $dialog.Controls.Add($strongPopup)

    $focusSettings = Get-FocusDoNotDisturb
    $focusDelayMinutes = Get-FocusMaxDelayMinutes
    $dialog.Tag.FocusDelayMinutes = $focusDelayMinutes
    $focusDnd = New-Object System.Windows.Forms.CheckBox
    $focusDnd.Text = '专注勿扰'
    $focusDnd.AutoSize = $true
    $focusDnd.Location = New-Object System.Drawing.Point(300, 260)
    $focusDnd.BackColor = $script:Colors.Surface
    $focusDnd.ForeColor = $script:Colors.Text
    $focusDnd.Checked = [bool]$focusSettings.Enabled
    $dialog.Controls.Add($focusDnd)

    $focusHelp = New-Object System.Windows.Forms.Label
    $focusHelp.Text = '?'
    $focusHelp.AutoSize = $false
    $focusHelp.Size = New-Object System.Drawing.Size(18, 18)
    $focusHelp.Location = New-Object System.Drawing.Point(382, 262)
    $focusHelp.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $focusHelp.BackColor = $script:Colors.BlueSoft
    $focusHelp.ForeColor = $script:Colors.Blue
    $focusHelp.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $focusHelp.Cursor = [System.Windows.Forms.Cursors]::Help
    $dialog.Controls.Add($focusHelp)

    $focusTooltip = New-Object System.Windows.Forms.ToolTip
    $focusTooltip.AutoPopDelay = 12000
    $focusTooltip.InitialDelay = 250
    $focusTooltip.ReshowDelay = 100
    $focusTooltip.ShowAlways = $true
    $focusTooltip.ToolTipTitle = '专注勿扰规则'
    $focusTooltip.IsBalloon = $true
    $focusRuleText = "提醒到点时，如果检测到你还在操作键鼠，就先不弹窗。`r`n键鼠静止 60 秒后再弹出提醒。`r`n最长只延迟设置的分钟数，到上限后会强制提醒。`r`n只影响弹窗时机，不会关闭或删除提醒。"
    $focusTooltip.SetToolTip($focusHelp, $focusRuleText)
    $focusTooltip.SetToolTip($focusDnd, $focusRuleText)

    $focusTooltip.SetToolTip($focusDnd, $focusRuleText)

    $focusDnd.Add_CheckedChanged({
        param($sender, $e)
        if (-not $sender.Checked) {
            $focusHint.Text = '专注勿扰已关闭。'
            return
        }

        $selectedDelay = Show-FocusDoNotDisturbDialog -OwnerForm $sender.FindForm()
        if ($null -eq $selectedDelay) {
            $sender.Checked = $false
            return
        }

        $sender.FindForm().Tag.FocusDelayMinutes = [int]$selectedDelay
    })

    $dailyTitle = New-Object System.Windows.Forms.Label
    $dailyTitle.Text = '每日提醒'
    $dailyTitle.AutoSize = $true
    $dailyTitle.Location = New-Object System.Drawing.Point(28, 306)
    $dailyTitle.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
    $dailyTitle.ForeColor = $script:Colors.Text
    $dialog.Controls.Add($dailyTitle)

    $dailyHint = New-Object System.Windows.Forms.Label
    $dailyHint.Text = '取消勾选可单独屏蔽；点“消息”可设置默认、自定义或随机消息。'
    $dailyHint.AutoSize = $true
    $dailyHint.Location = New-Object System.Drawing.Point(112, 308)
    $dailyHint.ForeColor = $script:Colors.Muted
    $dailyHint.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Regular)
    $dialog.Controls.Add($dailyHint)

    $dailyControls = @{}
    $addDailyRow = {
        param(
            [string]$Name,
            [int]$Top,
            [int]$DefaultHour,
            [int]$DefaultMinute
        )

        $item = $script:Config.DailyReminders.$Name
        $timeParts = Get-DailyReminderTimeParts -TimeText $item.Time -DefaultHour $DefaultHour -DefaultMinute $DefaultMinute

        $enabledBox = New-Object System.Windows.Forms.CheckBox
        $enabledBox.Text = (Get-DailyReminderLabel -Name $Name)
        $enabledBox.AutoSize = $false
        $enabledBox.Size = New-Object System.Drawing.Size(96, 28)
        $enabledBox.Location = New-Object System.Drawing.Point(28, $Top)
        $enabledBox.BackColor = $script:Colors.Surface
        $enabledBox.ForeColor = $script:Colors.Text
        $enabledBox.Checked = [bool]$item.Enabled
        $dialog.Controls.Add($enabledBox)

        $hourBox = New-Object System.Windows.Forms.NumericUpDown
        $hourBox.Location = New-Object System.Drawing.Point(136, $Top)
        $hourBox.Size = New-Object System.Drawing.Size(78, 30)
        $hourBox.Minimum = 0
        $hourBox.Maximum = 23
        $hourBox.TextAlign = [System.Windows.Forms.HorizontalAlignment]::Center
        $hourBox.Value = $timeParts.Hour
        $dialog.Controls.Add($hourBox)

        $colon = New-Object System.Windows.Forms.Label
        $colon.Text = ':'
        $colon.AutoSize = $false
        $colon.Size = New-Object System.Drawing.Size(18, 28)
        $colon.Location = New-Object System.Drawing.Point(218, ($Top + 2))
        $colon.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
        $colon.ForeColor = $script:Colors.Text
        $dialog.Controls.Add($colon)

        $minuteBox = New-Object System.Windows.Forms.NumericUpDown
        $minuteBox.Location = New-Object System.Drawing.Point(240, $Top)
        $minuteBox.Size = New-Object System.Drawing.Size(78, 30)
        $minuteBox.Minimum = 0
        $minuteBox.Maximum = 59
        $minuteBox.TextAlign = [System.Windows.Forms.HorizontalAlignment]::Center
        $minuteBox.Value = $timeParts.Minute
        $dialog.Controls.Add($minuteBox)

        $unitLabel = New-Object System.Windows.Forms.Label
        $unitLabel.Text = '时 : 分'
        $unitLabel.AutoSize = $true
        $unitLabel.Location = New-Object System.Drawing.Point(332, ($Top + 5))
        $unitLabel.ForeColor = $script:Colors.Muted
        $unitLabel.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Regular)
        $dialog.Controls.Add($unitLabel)

        $messageBtn = New-Object AppNoFocusButton
        $messageBtn.Text = '消息'
        $messageBtn.Size = New-Object System.Drawing.Size(56, 28)
        $messageBtn.Location = New-Object System.Drawing.Point(388, ($Top + 1))
        $messageBtn.BackColor = $script:Colors.Surface
        $messageBtn.ForeColor = $script:Colors.Text
        $messageBtn.FlatStyle = 'Flat'
        $messageBtn.FlatAppearance.BorderColor = $script:Colors.Border
        $messageBtn.FlatAppearance.BorderSize = 1
        $messageBtn.Tag = $Name
        $dialog.Controls.Add($messageBtn)

        $messageSummary = New-Object System.Windows.Forms.Label
        $messageSummary.AutoSize = $false
        $messageSummary.Size = New-Object System.Drawing.Size(96, 24)
        $messageSummary.Location = New-Object System.Drawing.Point(450, ($Top + 4))
        $messageSummary.ForeColor = $script:Colors.Muted
        $messageSummary.Font = New-Object System.Drawing.Font('Segoe UI', 8.5, [System.Drawing.FontStyle]::Regular)
        $messageSummary.Text = (Get-DailyReminderMessageSummary -Item $item)
        $dialog.Controls.Add($messageSummary)

        $messageBtn.Add_Click({
            param($sender, $e)
            Show-DailyReminderMessageDialog -OwnerForm $sender.FindForm() -Name ([string]$sender.Tag)
        })

        $dailyControls[$Name] = [pscustomobject]@{
            Enabled = $enabledBox
            Hour = $hourBox
            Minute = $minuteBox
            MessageButton = $messageBtn
            MessageSummary = $messageSummary
        }
    }

    & $addDailyRow -Name 'Lunch' -Top 342 -DefaultHour 11 -DefaultMinute 27
    & $addDailyRow -Name 'Dinner' -Top 380 -DefaultHour 17 -DefaultMinute 37
    & $addDailyRow -Name 'Overtime' -Top 418 -DefaultHour 20 -DefaultMinute 58

    $error = New-Object System.Windows.Forms.Label
    $error.AutoSize = $false
    $error.Text = ''
    $error.Location = New-Object System.Drawing.Point(28, 460)
    $error.Size = New-Object System.Drawing.Size(480, 22)
    $error.ForeColor = [System.Drawing.Color]::FromArgb(220, 38, 38)
    $dialog.Controls.Add($error)

    $stickyEnabled = New-Object System.Windows.Forms.CheckBox
    $stickyEnabled.Text = '启用便利贴（关闭主窗口后显示）'
    $stickyEnabled.AutoSize = $true
    $stickyEnabled.Location = New-Object System.Drawing.Point(28, 488)
    $stickyEnabled.BackColor = $script:Colors.Surface
    $stickyEnabled.ForeColor = $script:Colors.Text
    $stickyEnabled.Checked = [bool]$script:Config.Preferences.StickyNote.Enabled
    $dialog.Controls.Add($stickyEnabled)

    $saveBtn = New-Object AppNoFocusButton
    $saveBtn.Text = '保存'
    $saveBtn.Size = New-Object System.Drawing.Size(100, 36)
    $saveBtn.Location = New-Object System.Drawing.Point(312, 518)
    $saveBtn.BackColor = $script:Colors.Blue
    $saveBtn.ForeColor = [System.Drawing.Color]::White
    $saveBtn.FlatStyle = 'Flat'
    $saveBtn.FlatAppearance.BorderSize = 0
    $dialog.Controls.Add($saveBtn)

    $cancel = New-Object AppNoFocusButton
    $cancel.Text = '取消'
    $cancel.Size = New-Object System.Drawing.Size(100, 36)
    $cancel.Location = New-Object System.Drawing.Point(420, 518)
    $cancel.BackColor = $script:Colors.Surface
    $cancel.ForeColor = $script:Colors.Text
    $cancel.FlatStyle = 'Flat'
    $cancel.FlatAppearance.BorderColor = $script:Colors.Border
    $cancel.FlatAppearance.BorderSize = 1
    $dialog.Controls.Add($cancel)

    $saveBtn.Add_Click({
        param($sender, $e)

        try {
            Set-AutoStartEnabled -Enabled $autoStart.Checked
        }
        catch {
            $error.Text = $_.Exception.Message
            return
        }

        $themeMode = Get-ThemeFromIndex -Index $themeBox.SelectedIndex
        $script:Config.Mode = if ($modeTrip.Checked) { 'Trip' } else { 'Company' }
        $script:Config.Preferences.Theme = $themeMode
        $script:Config.Preferences.SoundEnabled = [bool]$soundEnabled.Checked
        $script:Config.Preferences.StrongPopup = [bool]$strongPopup.Checked
        Set-StickyEnabled -Enabled ([bool]$stickyEnabled.Checked)
        $script:Config.Preferences.FocusDoNotDisturb.Enabled = [bool]$focusDnd.Checked
        $script:Config.Preferences.FocusDoNotDisturb.IdleSeconds = 60
        $script:Config.Preferences.FocusDoNotDisturb.MaxDelayMinutes = [int]$dialog.Tag.FocusDelayMinutes
        $defs = @(Get-BuiltInIconDefinitions)
        $selectedIconIndex = [int]$iconBox.SelectedIndex
        if ($selectedIconIndex -eq 0) {
            Set-AppIconPreference -Mode 'FollowTheme'
        }
        elseif ($selectedIconIndex -ge 1 -and $selectedIconIndex -le $defs.Count) {
            Set-AppIconPreference -Mode 'BuiltIn' -BuiltIn $defs[$selectedIconIndex - 1].Key
        }
        else {
            $customPath = [string]$dialog.Tag.CustomIconPath
            if ([string]::IsNullOrWhiteSpace($customPath) -or -not (Test-Path -LiteralPath $customPath -PathType Leaf)) {
                $error.Text = '请选择有效的自定义图标文件。'
                return
            }
            Set-AppIconPreference -Mode 'Custom' -CustomPath $customPath
        }
        foreach ($name in 'Lunch', 'Dinner', 'Overtime') {
            $row = $dailyControls[$name]
            $timeText = Format-ReminderTime -Hour ([int]$row.Hour.Value) -Minute ([int]$row.Minute.Value)
            Set-DailyReminderSettings -Name $name -Enabled ([bool]$row.Enabled.Checked) -TimeText $timeText
            if ($row.MessageSummary) {
                $row.MessageSummary.Text = (Get-DailyReminderMessageSummary -Item $script:Config.DailyReminders.$name)
            }
        }
        $script:ThemeIcons.Clear()
        Save-Config
        Set-ThemeColors -Theme $themeMode
        if ($script:MainForm -and -not $script:MainForm.IsDisposed) {
            $script:MainForm.Icon = Get-AppIcon
        }
        Apply-MainTheme
        Update-MainStatus
        Update-ClockDisplay
        Write-AppLog -Event 'SettingsSaved' -Message ('主题={0}，每日提醒={1}，{2}' -f (Get-ThemeDisplayName -Value $themeMode), (Get-NextDailyText), (Get-FocusDoNotDisturbText))

        $dialog.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dialog.Close()
    })

    $cancel.Add_Click({
        param($sender, $e)
        $dialog.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $dialog.Close()
    })

    $dialog.Add_Shown({
        param($sender, $e)
        Enable-WindowGlass -Form $sender
        Start-FormFadeIn -Form $sender -TargetOpacity 0.98
    })

    $result = $dialog.ShowDialog($OwnerForm)
    if ($result -eq [System.Windows.Forms.DialogResult]::OK) {
        Show-Toast -Message '设置已保存' -Accent $script:Colors.Green
    }
}

function Show-ReminderPopup {
    param(
        [string]$TitleText,
        [string]$MessageText,
        [string]$KeyName,
        [bool]$Strong = $false,
        [bool]$Sound = $false
    )

    if ($script:ActivePopupForm -and -not $script:ActivePopupForm.IsDisposed -and $script:ActivePopupForm.Visible) {
        return $false
    }

    $script:ActivePopup = $null
    $script:ActivePopupForm = $null

    $popup = New-Object System.Windows.Forms.Form
    $popup.Text = $TitleText
    Set-FormThemeIdentity -Form $popup -Suffix $TitleText
    $popup.Tag = [pscustomobject]@{
        TitleText = $TitleText
        MessageText = $MessageText
        KeyName = $KeyName
        Strong = $Strong
        Sound = $Sound
    }
    $popup.StartPosition = 'CenterScreen'
    $popup.FormBorderStyle = 'FixedDialog'
    $popup.MaximizeBox = $false
    $popup.MinimizeBox = $false
    $popup.ShowInTaskbar = $true
    $popup.TopMost = $true
    $popup.BackColor = $script:Colors.Surface
    $popup.ClientSize = New-Object System.Drawing.Size(560, 300)
    $popup.Font = New-Object System.Drawing.Font('Segoe UI', 10)

    $popup.Add_FormClosed({
        $script:ActivePopup = $null
        $script:ActivePopupForm = $null
        Update-MainStatus
    })

    $left = New-Object System.Windows.Forms.Panel
    $left.Location = New-Object System.Drawing.Point(0, 0)
    $left.Size = New-Object System.Drawing.Size(0, 300)
    $left.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left
    $popup.Controls.Add($left)

    $headline = if ($Strong) {
        [System.Drawing.Color]::FromArgb(220, 38, 38)
    }
    elseif ($KeyName -eq 'Lunch') {
        $script:Colors.Blue
    }
    elseif ($KeyName -eq 'Dinner') {
        $script:Colors.Orange
    }
    elseif ($KeyName -eq 'Overtime') {
        $script:Colors.Purple
    }
    else {
        $script:Colors.Green
    }
    Set-GradientPanel -Control $left -LeftColor $headline -RightColor $script:Colors.Green

    $body = New-Object System.Windows.Forms.Panel
    $body.Location = New-Object System.Drawing.Point(0, 0)
    $body.Size = New-Object System.Drawing.Size(560, 300)
    $body.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
    $body.BackColor = $script:Colors.Surface
    $popup.Controls.Add($body)

    $title = New-Object System.Windows.Forms.Label
    $title.AutoSize = $false
    $title.Text = $TitleText
    $title.Location = New-Object System.Drawing.Point(24, 24)
    $title.Size = New-Object System.Drawing.Size(376, 42)
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 20, [System.Drawing.FontStyle]::Bold)
    $title.ForeColor = $script:Colors.Text
    $body.Controls.Add($title)

    $popupArt = New-Object System.Windows.Forms.PictureBox
    $popupArt.Location = New-Object System.Drawing.Point(420, 20)
    $popupArt.Size = New-Object System.Drawing.Size(104, 104)
    $popupArt.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
    $popupArt.BackColor = Get-ThemeImageBackColor -Theme $script:Config.Preferences.Theme
    $popupArt.BorderStyle = [System.Windows.Forms.BorderStyle]::None
    $popupArt.Visible = $false
    Set-ThemedPicture -PictureBox $popupArt -Kind 'popup'
    $body.Controls.Add($popupArt)

    $message = New-Object System.Windows.Forms.Label
    $message.AutoSize = $false
    $message.Text = $MessageText
    $message.Location = New-Object System.Drawing.Point(24, 80)
    $message.Size = New-Object System.Drawing.Size(370, 62)
    $message.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Regular)
    $message.ForeColor = $script:Colors.Muted
    $body.Controls.Add($message)

    $themeRibbon = New-Object System.Windows.Forms.Label
    $themeRibbon.AutoSize = $false
    $themeRibbon.Text = Get-ThemeElementText -Value $script:Config.Preferences.Theme
    $themeRibbon.Location = New-Object System.Drawing.Point(300, 154)
    $themeRibbon.Size = New-Object System.Drawing.Size(212, 36)
    $themeRibbon.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $themeRibbon.BackColor = $script:Colors.PurpleSoft
    $themeRibbon.ForeColor = $script:Colors.Purple
    $themeRibbon.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
    $body.Controls.Add($themeRibbon)

    $snooze5 = New-Object AppNoFocusButton
    $snooze5.Text = '5分钟后'
    $snooze5.Size = New-Object System.Drawing.Size(82, 36)
    $snooze5.Location = New-Object System.Drawing.Point(24, 154)
    $snooze5.BackColor = $script:Colors.OrangeSoft
    $snooze5.ForeColor = $script:Colors.Orange
    $snooze5.FlatStyle = 'Flat'
    $snooze5.FlatAppearance.BorderColor = $script:Colors.Border
    $snooze5.FlatAppearance.BorderSize = 1
    $body.Controls.Add($snooze5)

    $snooze10 = New-Object AppNoFocusButton
    $snooze10.Text = '10分钟后'
    $snooze10.Size = New-Object System.Drawing.Size(82, 36)
    $snooze10.Location = New-Object System.Drawing.Point(114, 154)
    $snooze10.BackColor = $script:Colors.OrangeSoft
    $snooze10.ForeColor = $script:Colors.Orange
    $snooze10.FlatStyle = 'Flat'
    $snooze10.FlatAppearance.BorderColor = $script:Colors.Border
    $snooze10.FlatAppearance.BorderSize = 1
    $body.Controls.Add($snooze10)

    $snooze30 = New-Object AppNoFocusButton
    $snooze30.Text = '30分钟后'
    $snooze30.Size = New-Object System.Drawing.Size(82, 36)
    $snooze30.Location = New-Object System.Drawing.Point(204, 154)
    $snooze30.BackColor = $script:Colors.OrangeSoft
    $snooze30.ForeColor = $script:Colors.Orange
    $snooze30.FlatStyle = 'Flat'
    $snooze30.FlatAppearance.BorderColor = $script:Colors.Border
    $snooze30.FlatAppearance.BorderSize = 1
    $body.Controls.Add($snooze30)

    $settings = New-Object AppNoFocusButton
    $settings.Text = '设置下次单次提醒时间'
    $settings.Size = New-Object System.Drawing.Size(210, 42)
    $settings.Location = New-Object System.Drawing.Point(24, 204)
    $settings.BackColor = $script:Colors.Blue
    $settings.ForeColor = [System.Drawing.Color]::White
    $settings.FlatStyle = 'Flat'
    $settings.FlatAppearance.BorderSize = 0
    $body.Controls.Add($settings)

    $know = New-Object AppNoFocusButton
    $know.Text = '朕知道了'
    $know.Size = New-Object System.Drawing.Size(120, 42)
    $know.Location = New-Object System.Drawing.Point(246, 204)
    $know.BackColor = $script:Colors.Surface
    $know.ForeColor = $script:Colors.Text
    $know.FlatStyle = 'Flat'
    $know.FlatAppearance.BorderColor = $script:Colors.Border
    $know.FlatAppearance.BorderSize = 1
    $body.Controls.Add($know)

    $footer = New-Object System.Windows.Forms.Label
    $footer.AutoSize = $false
    $footer.Text = if ($Strong) {
        '强提醒已开启：忙完再看可点贪睡，点击“朕知道了”即可关闭。'
    }
    else {
        '提示：忙完再看可点贪睡，点击“朕知道了”即可关闭。'
    }
    $footer.Location = New-Object System.Drawing.Point(24, 258)
    $footer.Size = New-Object System.Drawing.Size(488, 22)
    $footer.ForeColor = $script:Colors.Muted
    $body.Controls.Add($footer)

    $snoozeHandler = {
        param($sender, $e)
        $state = $sender.Tag
        Set-SnoozeReminder -TitleText $state.TitleText -MessageText $state.MessageText -KeyName $state.KeyName -Minutes ([int]$state.Minutes)
        $sender.FindForm().Close()
    }

    $snooze5.Tag = [pscustomobject]@{
        Minutes = 5
        TitleText = $TitleText
        MessageText = $MessageText
        KeyName = $KeyName
    }
    $snooze10.Tag = [pscustomobject]@{
        Minutes = 10
        TitleText = $TitleText
        MessageText = $MessageText
        KeyName = $KeyName
    }
    $snooze30.Tag = [pscustomobject]@{
        Minutes = 30
        TitleText = $TitleText
        MessageText = $MessageText
        KeyName = $KeyName
    }
    $snooze5.Add_Click($snoozeHandler)
    $snooze10.Add_Click($snoozeHandler)
    $snooze30.Add_Click($snoozeHandler)

    $settings.Add_Click({
        param($sender, $e)
        Show-SingleReminderDialog -OwnerForm $sender.FindForm()
    })

    $know.Add_Click({
        param($sender, $e)
        $state = $sender.FindForm().Tag
        Write-AppLog -Event 'PopupAcknowledged' -Message ('{0} | Key={1}' -f $state.TitleText, $state.KeyName)
        $sender.FindForm().Close()
    })

    $popup.Add_Shown({
        param($sender, $e)
        try {
            $state = $sender.Tag
            Enable-WindowGlass -Form $sender
            Start-FormFadeIn -Form $sender -TargetOpacity 0.98
            if ([bool]$state.Sound) {
                Play-ReminderSound -Strong ([bool]$state.Strong)
            }
            $sender.Activate()
        }
        catch {
            Write-AppLog -Event 'PopupShownFailed' -Message $_.Exception.Message -Level 'ERROR'
        }
    })

    $script:ActivePopup = $KeyName
    $script:ActivePopupForm = $popup
    Write-AppLog -Event 'PopupShown' -Message ('{0} | {1} | Key={2}' -f $TitleText, $MessageText, $KeyName)

    try {
        [void]$popup.Show()
        return $true
    }
    catch {
        $script:ActivePopup = $null
        $script:ActivePopupForm = $null
        return $false
    }
}

function Test-ReminderDue {
    param(
        [datetime]$Now,
        [string]$ReminderTime,
        [string]$LastFiredDate
    )

    try {
        $target = Get-ScheduledDateTime -TimeText $ReminderTime
    }
    catch {
        return $false
    }

    return (Test-ReminderReady -Now $Now -DueAt $target -LastFiredDate $LastFiredDate)
}

function Check-Reminders {
    $now = [datetime]::Now
    if ($script:Config.Mode -eq 'Trip') {
        Update-MainStatus
        return
    }

    if (Test-TodayPauseActive) {
        Update-MainStatus
        return
    }

    if ($script:Config.SnoozeReminder -and [bool]$script:Config.SnoozeReminder.Enabled) {
        $snoozeUntil = Get-SnoozeUntil
        if ($null -ne $snoozeUntil -and $now -ge $snoozeUntil) {
            if (Test-FocusShouldDelay -Now $now -DueAt $snoozeUntil) {
                Update-MainStatus
                return
            }

            if (Show-ReminderPopup -TitleText $script:Config.SnoozeReminder.Title -MessageText $script:Config.SnoozeReminder.Message -KeyName $script:Config.SnoozeReminder.KeyName -Strong ([bool]$script:Config.Preferences.StrongPopup) -Sound ([bool]$script:Config.Preferences.SoundEnabled)) {
                Write-AppLog -Event 'SnoozeFired' -Message ('贪睡提醒触发：{0}' -f $script:Config.SnoozeReminder.Title)
                $script:Config.SnoozeReminder.Enabled = $false
                $script:Config.SnoozeReminder.Until = $null
                Save-Config
                Update-MainStatus
                return
            }
        }
    }

    foreach ($name in 'Lunch', 'Dinner', 'Overtime') {
        $item = $script:Config.DailyReminders.$name
        if (-not $item.Enabled) {
            continue
        }

        try {
            $dueAt = Get-ScheduledDateTime -TimeText $item.Time
        }
        catch {
            continue
        }

        if (Test-ReminderReady -Now $now -DueAt $dueAt -LastFiredDate $item.LastFiredDate) {
            $messageMode = if ($item.PSObject.Properties.Name -contains 'MessageMode') { [string]$item.MessageMode } else { 'Default' }
            $customMessage = if ($item.PSObject.Properties.Name -contains 'CustomMessage') { [string]$item.CustomMessage } else { '' }
            $popupMessage = Get-DailyReminderMessage -Name $name -TimeText $item.Time -MessageMode $messageMode -CustomMessage $customMessage
            $item.Message = $popupMessage
            Start-TrayIconBlink
            Show-WindowsToast -Title $item.Title -Message $popupMessage
            if (Show-ReminderPopup -TitleText $item.Title -MessageText $popupMessage -KeyName $name -Strong ([bool]$script:Config.Preferences.StrongPopup) -Sound ([bool]$script:Config.Preferences.SoundEnabled)) {
                Write-AppLog -Event 'DailyFired' -Message ('{0} 提醒触发，计划时间 {1}' -f (Get-DailyReminderLabel -Name $name), $item.Time)
                $item.LastFiredDate = $now.ToString('yyyy-MM-dd')
                Save-Config
                Update-MainStatus
                return
            }
        }
    }

    foreach ($item in (Get-CustomReminderList)) {
        if (-not [bool]$item.Enabled) {
            continue
        }

        $dueAt = Get-CustomReminderDueAt -Item $item
        if ($null -eq $dueAt) {
            continue
        }

        $repeatMinutes = Get-CustomReminderRepeatMinutes -Item $item
        if ($repeatMinutes -gt 0 -and $dueAt -lt $now.AddMinutes(-10)) {
            $nextAt = $dueAt
            while ($nextAt -le $now) {
                $nextAt = $nextAt.AddMinutes($repeatMinutes)
            }
            $item.At = $nextAt.ToString('o')
            $item.Time = $nextAt.ToString('HH:mm')
            $item.LastFiredDate = $null
            Save-Config
            continue
        }

        if (Test-ReminderReady -Now $now -DueAt $dueAt -LastFiredDate $item.LastFiredDate) {
            Start-TrayIconBlink
            Show-WindowsToast -Title $item.Title -Message $item.Message
            if (Show-ReminderPopup -TitleText $item.Title -MessageText $item.Message -KeyName ('Custom:{0}' -f $item.Id) -Strong ([bool]$item.Strong) -Sound ([bool]$item.Sound)) {
                Write-AppLog -Event 'CustomFired' -Message ('{0} 提醒触发，计划时间 {1}' -f $item.Title, $item.Time)
                if ($repeatMinutes -gt 0) {
                    $nextAt = $now.AddMinutes($repeatMinutes)
                    $item.At = $nextAt.ToString('o')
                    $item.Time = $nextAt.ToString('HH:mm')
                    $item.LastFiredDate = $null
                }
                else {
                    $item.LastFiredDate = $now.ToString('yyyy-MM-dd')
                }
                Save-Config
                Update-MainStatus
                return
            }
        }
    }

    $single = $script:Config.SingleReminder
    if ($single.Enabled -and -not $single.Triggered -and -not [string]::IsNullOrWhiteSpace($single.At)) {
        $when = ConvertTo-SingleReminderDateTime -At $single.At -BaseNow $now
        if ($null -ne $when -and (Test-ReminderReady -Now $now -DueAt $when -LastFiredDate $null)) {
            Start-TrayIconBlink
            Show-WindowsToast -Title $single.Label -Message $single.Message
            if (Show-ReminderPopup -TitleText $single.Label -MessageText $single.Message -KeyName 'Single' -Strong ([bool]$script:Config.Preferences.StrongPopup) -Sound ([bool]$script:Config.Preferences.SoundEnabled)) {
                Write-AppLog -Event 'SingleFired' -Message ('单次提醒触发：{0}' -f (Format-SingleReminderDisplay -At $when))
                $script:Config.SingleReminder.Triggered = $true
                Save-Config
                Update-MainStatus
            }
        }
    }
}

function Build-MainForm {
    $form = New-Object System.Windows.Forms.Form
    $form.Text = $script:AppName
    Set-FormThemeIdentity -Form $form
    $form.StartPosition = 'CenterScreen'
    $form.BackColor = $script:Colors.Background
    $form.ClientSize = Get-MainWindowClientSize
    $form.MinimumSize = New-Object System.Drawing.Size(680, 460)
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 10)
    Set-FormBackdrop -Form $form

    $form.Add_FormClosing({
        param($sender, $e)

        Save-MainWindowClientSize -Form $sender
        if (-not $script:ShouldExit) {
            $e.Cancel = $true
            if ($script:MainForm) {
                $script:MainForm.Hide()
            }
            elseif ($sender) {
                $sender.Hide()
            }
            Show-StickyNote
        }
    })

    $form.Add_ResizeEnd({
        param($sender, $e)
        Save-MainWindowClientSize -Form $sender
    })

    $form.Add_Resize({
        try {
            if ($script:MainThemeControls -and $script:MainThemeControls.Form -and -not $script:MainThemeControls.Form.IsDisposed) {
                Apply-MainThemeLayout
            }
        }
        catch {
            Write-AppLog -Event 'MainLayoutResizeFailed' -Message $_.Exception.Message -Level 'WARN'
        }
    })

    $top = New-Object System.Windows.Forms.Panel
    $top.Dock = 'Top'
    $top.Height = 0
    $form.Controls.Add($top)

    $themeBanner = New-Object System.Windows.Forms.PictureBox
    $themeBanner.Location = New-Object System.Drawing.Point(378, 86)
    $themeBanner.Size = New-Object System.Drawing.Size(310, 22)
    $themeBanner.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
    $themeBanner.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
    $themeBanner.BackColor = $script:Colors.Background
    $themeBanner.Visible = $false
    $form.Controls.Add($themeBanner)

    $title = New-Object System.Windows.Forms.Label
    $title.Text = ''
    $title.AutoSize = $true
    $title.Location = New-Object System.Drawing.Point(28, 30)
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 22, [System.Drawing.FontStyle]::Bold)
    $title.ForeColor = $script:Colors.Text
    $form.Controls.Add($title)

    $themeIcon = New-Object System.Windows.Forms.PictureBox
    $themeIcon.Location = New-Object System.Drawing.Point(28, 26)
    $themeIcon.Size = New-Object System.Drawing.Size(64, 64)
    $themeIcon.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
    $themeIcon.BackColor = $script:Colors.Background
    $themeIcon.Visible = $false
    $form.Controls.Add($themeIcon)

    $clockPanel = New-Object System.Windows.Forms.Panel
    $clockPanel.Size = New-Object System.Drawing.Size(210, 58)
    $clockPanel.Location = New-Object System.Drawing.Point(478, 28)
    $clockPanel.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
    $clockPanel.BackColor = $script:Colors.Surface
    $clockPanel.BorderStyle = 'None'
    Set-GlassPanel -Control $clockPanel -Radius 18
    $form.Controls.Add($clockPanel)

    $clockCaption = New-Object System.Windows.Forms.Label
    $clockCaption.Text = '当前时间'
    $clockCaption.AutoSize = $true
    $clockCaption.Location = New-Object System.Drawing.Point(14, 9)
    $clockCaption.ForeColor = $script:Colors.Muted
    $clockCaption.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Regular)
    $clockPanel.Controls.Add($clockCaption)

    $script:ClockLabel = New-Object System.Windows.Forms.Label
    $script:ClockLabel.Text = '--:--:--'
    $script:ClockLabel.AutoSize = $false
    $script:ClockLabel.Location = New-Object System.Drawing.Point(88, 6)
    $script:ClockLabel.Size = New-Object System.Drawing.Size(108, 26)
    $script:ClockLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight
    $script:ClockLabel.ForeColor = $script:Colors.Blue
    $script:ClockLabel.Font = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold)
    $clockPanel.Controls.Add($script:ClockLabel)

    $script:ClockDateLabel = New-Object System.Windows.Forms.Label
    $script:ClockDateLabel.Text = ''
    $script:ClockDateLabel.AutoSize = $false
    $script:ClockDateLabel.Location = New-Object System.Drawing.Point(14, 34)
    $script:ClockDateLabel.Size = New-Object System.Drawing.Size(182, 18)
    $script:ClockDateLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight
    $script:ClockDateLabel.ForeColor = $script:Colors.Muted
    $script:ClockDateLabel.Font = New-Object System.Drawing.Font('Segoe UI', 8.5, [System.Drawing.FontStyle]::Regular)
    $clockPanel.Controls.Add($script:ClockDateLabel)

    $themeBadge = New-Object System.Windows.Forms.Label
    $themeBadge.Text = Get-ThemeElementText -Value $script:Config.Preferences.Theme
    $themeBadge.AutoSize = $true
    $themeBadge.Location = New-Object System.Drawing.Point(108, 66)
    $themeBadge.ForeColor = $script:Colors.Purple
    $themeBadge.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($themeBadge)

    $card = New-Object System.Windows.Forms.Panel
    $card.Location = New-Object System.Drawing.Point(28, 112)
    $card.Size = New-Object System.Drawing.Size(660, 220)
    $card.BackColor = $script:Colors.Surface
    $card.BorderStyle = 'None'
    Set-GlassPanel -Control $card -Radius 22
    $form.Controls.Add($card)

    $statusTitle = New-Object System.Windows.Forms.Label
    $statusTitle.Text = ''
    $statusTitle.AutoSize = $true
    $statusTitle.Location = New-Object System.Drawing.Point(20, 18)
    $statusTitle.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
    $statusTitle.ForeColor = $script:Colors.Text
    $statusTitle.Visible = $false
    $card.Controls.Add($statusTitle)

    $script:StatusLabel = New-Object System.Windows.Forms.Label
    $script:StatusLabel.Text = '当前模式：公司上班'
    $script:StatusLabel.AutoSize = $true
    $script:StatusLabel.Location = New-Object System.Drawing.Point(20, 18)
    $script:StatusLabel.Font = New-Object System.Drawing.Font('Segoe UI', 12, [System.Drawing.FontStyle]::Regular)
    $script:StatusLabel.ForeColor = $script:Colors.Blue
    $script:StatusLabel.Visible = $true
    $card.Controls.Add($script:StatusLabel)

    $script:DetailLabel = New-Object System.Windows.Forms.Label
    $script:DetailLabel.AutoSize = $false
    $script:DetailLabel.Text = ''
    $script:DetailLabel.Location = New-Object System.Drawing.Point(20, 188)
    $script:DetailLabel.Size = New-Object System.Drawing.Size(620, 24)
    $script:DetailLabel.ForeColor = $script:Colors.Muted
    $script:DetailLabel.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Regular)
    $card.Controls.Add($script:DetailLabel)

    $dailyRows = @{}
    $addMainDailyRow = {
        param(
            [string]$Name,
            [int]$Top
        )

        $timeLabel = New-Object System.Windows.Forms.Label
        $timeLabel.AutoSize = $false
        $timeLabel.Text = ''
        $timeLabel.Location = New-Object System.Drawing.Point(20, $Top)
        $timeLabel.Size = New-Object System.Drawing.Size(190, 26)
        $timeLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
        $timeLabel.Font = New-Object System.Drawing.Font('Segoe UI', 10.5, [System.Drawing.FontStyle]::Regular)
        $timeLabel.ForeColor = $script:Colors.Text
        $card.Controls.Add($timeLabel)

        $stateLabel = New-Object System.Windows.Forms.Label
        $stateLabel.AutoSize = $false
        $stateLabel.Text = ''
        $stateLabel.Location = New-Object System.Drawing.Point(226, $Top)
        $stateLabel.Size = New-Object System.Drawing.Size(250, 26)
        $stateLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
        $stateLabel.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Regular)
        $stateLabel.ForeColor = $script:Colors.Muted
        $card.Controls.Add($stateLabel)

        $toggleButton = New-Object AppNoFocusButton
        $toggleButton.Name = $Name
        $toggleButton.Text = '屏蔽'
        $toggleButton.Size = New-Object System.Drawing.Size(92, 28)
        $toggleButton.Location = New-Object System.Drawing.Point(548, ($Top - 1))
        $toggleButton.FlatStyle = 'Flat'
        $toggleButton.FlatAppearance.BorderSize = 1
        $card.Controls.Add($toggleButton)
        $toggleButton.Add_Click({
            param($sender, $e)
            Toggle-DailyReminderBlock -Name $sender.Name
        })

        $dailyRows[$Name] = [pscustomobject]@{
            TimeLabel = $timeLabel
            StateLabel = $stateLabel
            ToggleButton = $toggleButton
        }
    }

    & $addMainDailyRow -Name 'Lunch' -Top 74
    & $addMainDailyRow -Name 'Dinner' -Top 104
    & $addMainDailyRow -Name 'Overtime' -Top 134
    $script:DailyReminderRows = $dailyRows

    $btnCustom = New-Object AppNoFocusButton
    $btnCustom.Text = '设置'
    $btnCustom.Size = New-Object System.Drawing.Size(86, 34)
    $btnCustom.Location = New-Object System.Drawing.Point(602, 356)
    $btnCustom.BackColor = $script:Colors.BlueSoft
    $btnCustom.ForeColor = $script:Colors.Blue
    $btnCustom.FlatStyle = 'Flat'
    $btnCustom.FlatAppearance.BorderColor = $script:Colors.Border
    $btnCustom.FlatAppearance.BorderSize = 1
    $form.Controls.Add($btnCustom)

    $btnSettings = New-Object AppNoFocusButton
    $btnSettings.Text = '设置'
    $btnSettings.Size = New-Object System.Drawing.Size(102, 44)
    $btnSettings.Location = New-Object System.Drawing.Point(468, 356)
    $btnSettings.BackColor = $script:Colors.Purple
    $btnSettings.ForeColor = [System.Drawing.Color]::White
    $btnSettings.FlatStyle = 'Flat'
    $btnSettings.FlatAppearance.BorderSize = 0
    $btnSettings.Visible = $false
    $form.Controls.Add($btnSettings)

    $btnExit = New-Object AppNoFocusButton
    $btnExit.Text = '退出'
    $btnExit.Size = New-Object System.Drawing.Size(80, 44)
    $btnExit.Location = New-Object System.Drawing.Point(608, 356)
    $btnExit.BackColor = $script:Colors.Surface
    $btnExit.ForeColor = $script:Colors.Text
    $btnExit.FlatStyle = 'Flat'
    $btnExit.FlatAppearance.BorderColor = $script:Colors.Border
    $btnExit.FlatAppearance.BorderSize = 1
    $btnExit.Visible = $false
    $form.Controls.Add($btnExit)

    $btnPauseToday = New-Object AppNoFocusButton
    $btnPauseToday.Text = '今日暂停'
    $btnPauseToday.Size = New-Object System.Drawing.Size(102, 34)
    $btnPauseToday.Location = New-Object System.Drawing.Point(468, 414)
    $btnPauseToday.BackColor = $script:Colors.OrangeSoft
    $btnPauseToday.ForeColor = $script:Colors.Orange
    $btnPauseToday.FlatStyle = 'Flat'
    $btnPauseToday.FlatAppearance.BorderColor = $script:Colors.Border
    $btnPauseToday.FlatAppearance.BorderSize = 1
    $btnPauseToday.Visible = $false
    $form.Controls.Add($btnPauseToday)

    $tip = New-Object System.Windows.Forms.Label
    $tip.Text = '关闭窗口只会缩到系统托盘，设置里面的退出按钮才会完全退出程序哦。'
    $tip.AutoSize = $true
    $tip.Location = New-Object System.Drawing.Point(28, 422)
    $tip.ForeColor = $script:Colors.Muted
    $form.Controls.Add($tip)

    $script:MainThemeControls = [pscustomobject]@{
        Form = $form
        Top = $top
        ThemeBanner = $themeBanner
        ThemeIcon = $themeIcon
        Title = $title
        ThemeBadge = $themeBadge
        ClockPanel = $clockPanel
        ClockCaption = $clockCaption
        Card = $card
        StatusTitle = $statusTitle
        BtnCustom = $btnCustom
        BtnSettings = $btnSettings
        BtnExit = $btnExit
        BtnPauseToday = $btnPauseToday
        Tip = $tip
    }
    Apply-MainTheme

    $moreMenu = New-Object System.Windows.Forms.ContextMenuStrip
    $miMoreStats = $moreMenu.Items.Add('本周统计')
    $miMoreCustom = $moreMenu.Items.Add('自定义提醒')
    $miMoreTest = $moreMenu.Items.Add('测试弹窗')
    $miMorePauseToday = $moreMenu.Items.Add('今日暂停提醒')
    $miMoreWorkSchedule = $moreMenu.Items.Add('工作制')
    $miMoreSettings = $moreMenu.Items.Add('更多设置')
    [void]$moreMenu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
    $miMoreExit = $moreMenu.Items.Add('退出')
    $moreMenu.Tag = [pscustomobject]@{
        PauseTodayItem = $miMorePauseToday
    }
    Apply-AppMenuTheme -Menu $moreMenu
    $btnCustom.ContextMenuStrip = $moreMenu
    $moreMenu.Add_Opening({
        param($sender, $e)
        $pauseItem = $sender.Tag.PauseTodayItem
        if ($pauseItem) {
            $pauseItem.Text = if (Test-TodayPauseActive) { '恢复今日提醒' } else { '今日暂停提醒' }
        }
    })

    $btnCustom.Add_Click({
        param($sender, $e)
        $sender.ContextMenuStrip.Show($sender, 0, $sender.Height)
    })
    $miMoreStats.Add_Click({
        param($sender, $e)
        $ownerForm = if ($sender.Owner -and $sender.Owner.SourceControl) { $sender.Owner.SourceControl.FindForm() } else { $script:MainForm }
        Show-MealStatsDialog -OwnerForm $ownerForm
    })
    $miMoreCustom.Add_Click({
        param($sender, $e)
        $ownerForm = if ($sender.Owner -and $sender.Owner.SourceControl) { $sender.Owner.SourceControl.FindForm() } else { $script:MainForm }
        Show-CustomRemindersDialog -OwnerForm $ownerForm
    })
    $miMoreTest.Add_Click({
        [void](Show-ReminderPopup -TitleText '测试弹窗' -MessageText '这是一个测试弹窗，用来确认界面和按钮效果。' -KeyName 'Test' -Strong ([bool]$script:Config.Preferences.StrongPopup) -Sound ([bool]$script:Config.Preferences.SoundEnabled))
    })
    $miMorePauseToday.Add_Click({
        Toggle-TodayPause
    })
    $miMoreWorkSchedule.Add_Click({
        param($sender, $e)
        $ownerForm = if ($sender.Owner -and $sender.Owner.SourceControl) { $sender.Owner.SourceControl.FindForm() } else { $script:MainForm }
        Show-WorkScheduleDialog -OwnerForm $ownerForm
    })
    $miMoreSettings.Add_Click({
        param($sender, $e)
        $ownerForm = if ($sender.Owner -and $sender.Owner.SourceControl) { $sender.Owner.SourceControl.FindForm() } else { $script:MainForm }
        Show-SettingsDialog -OwnerForm $ownerForm
    })
    $miMoreExit.Add_Click({
        param($sender, $e)
        $ownerForm = if ($sender.Owner -and $sender.Owner.SourceControl) { $sender.Owner.SourceControl.FindForm() } else { $script:MainForm }
        $script:ShouldExit = $true
        $ownerForm.Close()
    })
    $btnSettings.Add_Click({
        param($sender, $e)
        Show-SettingsDialog -OwnerForm $sender.FindForm()
    })
    $btnPauseToday.Add_Click({
        Toggle-TodayPause
    })
    $btnExit.Add_Click({
        param($sender, $e)
        $script:ShouldExit = $true
        $sender.FindForm().Close()
    })

    $form.Add_Shown({
        param($sender, $e)

        if ($script:TrayIcon -eq $null) {
            $script:TrayIcon = New-Object System.Windows.Forms.NotifyIcon
            $script:TrayIcon.Icon = Get-AppIcon
            $script:TrayIcon.Text = Get-ThemeWindowTitle -Theme $script:Config.Preferences.Theme
            $trayMenu = New-Object System.Windows.Forms.ContextMenuStrip
            $trayMenu.Name = 'TrayMenu'

            $miNextReminder = $trayMenu.Items.Add((Get-NextReminderInfo))
            $miNextReminder.Name = 'NextReminder'
            $miNextReminder.Enabled = $false
            [void]$trayMenu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
            $miShow = $trayMenu.Items.Add('显示主界面')
            $miPauseToday = $trayMenu.Items.Add('今日暂停提醒')
            $miStats = $trayMenu.Items.Add('本周统计')
            $miCustom = $trayMenu.Items.Add('自定义提醒')
            $miWorkSchedule = $trayMenu.Items.Add('工作制')
            $miSettings = $trayMenu.Items.Add('设置')
            $miSticky = $trayMenu.Items.Add('启用便利贴')
            $miSticky.CheckOnClick = $false
            $miSticky.Checked = [bool]$script:Config.Preferences.StickyNote.Enabled
            [void]$trayMenu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
            $miExit = $trayMenu.Items.Add('退出')
            Apply-AppMenuTheme -Menu $trayMenu
            $trayMenu.ShowCheckMargin = $true

            $miShow.Add_Click({
                Show-MainWindow
            })
            $miPauseToday.Add_Click({ Toggle-TodayPause })
            $miStats.Add_Click({
                Show-MainWindow
                Show-MealStatsDialog -OwnerForm $script:MainForm
            })
            $miCustom.Add_Click({
                Show-MainWindow
                Show-CustomRemindersDialog -OwnerForm $script:MainForm
            })
            $miWorkSchedule.Add_Click({
                Show-MainWindow
                Show-WorkScheduleDialog -OwnerForm $script:MainForm
            })
            $miSettings.Add_Click({
                Show-MainWindow
                Show-SettingsDialog -OwnerForm $script:MainForm
            })
            $miSticky.Add_Click({
                Set-StickyEnabled -Enabled (-not [bool]$script:Config.Preferences.StickyNote.Enabled)
                Save-Config
            })
            $miExit.Add_Click({
                $script:ShouldExit = $true
                $script:TrayIcon.Visible = $false
            $script:TrayIcon.Dispose()
            $script:TrayIcon = $null
            $script:TrayPauseTodayItem = $null
            $script:TrayNextReminderItem = $null
            $script:MainForm.Close()
        })

            $script:TrayIcon.ContextMenuStrip = $trayMenu
            $script:TrayPauseTodayItem = $miPauseToday
            $script:TrayNextReminderItem = $miNextReminder
            $script:StickyTrayItem = $miSticky
            $trayMenu.Add_Opening({
                param($sender, $e)
                if ($script:TrayNextReminderItem) {
                    $script:TrayNextReminderItem.Text = Get-NextReminderInfo
                }
                if ($script:TrayPauseTodayItem) {
                    $script:TrayPauseTodayItem.Text = if (Test-TodayPauseActive) { '恢复今日提醒' } else { '今日暂停提醒' }
                }
                if ($script:StickyTrayItem) { $script:StickyTrayItem.Checked = [bool]$script:Config.Preferences.StickyNote.Enabled }
                Update-AppMenuWidths -Menu $sender
            })
            $script:TrayIcon.Visible = $true
            $script:TrayIcon.Add_MouseClick({
                param($sender, $e)
                Stop-TrayIconBlink
                if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
                    Show-MainWindow
                }
            })
            $script:TrayIcon.Add_DoubleClick({
                Stop-TrayIconBlink
                Show-MainWindow
            })
        }

        Enable-WindowGlass -Form $sender
        Start-FormFadeIn -Form $sender -TargetOpacity 0.98
        $sender.Show()
        $sender.BringToFront()
        $sender.Activate()
        [void][MealStickyForm]::SetForegroundWindow($sender.Handle)
    })

    $reminderTimer = New-Object System.Windows.Forms.Timer
    $reminderTimer.Interval = 15000
    $reminderTimer.Add_Tick({ Check-Reminders })
    $reminderTimer.Add_Tick({ Update-MainStatus })
    $reminderTimer.Add_Tick({ Update-TrayStats })

    $clockTimer = New-Object System.Windows.Forms.Timer
    $clockTimer.Interval = 1000
    $clockTimer.Add_Tick({ Update-ClockDisplay })

    $showRequestTimer = New-Object System.Windows.Forms.Timer
    $showRequestTimer.Interval = 1000
    $showRequestTimer.Add_Tick({ Check-MainWindowShowRequest })

    $form.Tag = [pscustomobject]@{
        ReminderTimer = $reminderTimer
        ClockTimer = $clockTimer
        ShowRequestTimer = $showRequestTimer
    }

    $form.Add_Load({
        param($sender, $e)
        Initialize-ShowRequestState
        Update-MainStatus
        Update-ClockDisplay
        Check-Reminders
        $sender.Tag.ReminderTimer.Start()
        $sender.Tag.ClockTimer.Start()
        $sender.Tag.ShowRequestTimer.Start()
    })

    $form.Add_FormClosed({
        param($sender, $e)
        if ($script:StickyForm -and -not $script:StickyForm.IsDisposed) { $script:StickyForm.Dispose() }
        $sender.Tag.ReminderTimer.Stop()
        $sender.Tag.ClockTimer.Stop()
        $sender.Tag.ShowRequestTimer.Stop()
        if ($script:TrayIcon) {
            $script:TrayIcon.Visible = $false
            $script:TrayIcon.Dispose()
            $script:TrayIcon = $null
            $script:TrayPauseTodayItem = $null
            $script:TrayNextReminderItem = $null
            $script:StickyTrayItem = $null
        }
    })

    return $form
}

if (-not (Initialize-SingleInstance)) {
    Request-MainWindowShow
    Write-AppLog -Event 'StartupSkipped' -Message '已有实例运行，已请求显示主界面' -Level 'WARN'
    exit 0
}

$null = Initialize-AppStorage
$script:Config = Load-Config
Write-AppLog -Event 'Startup' -Message ('程序启动，配置版本={0}，模式={1}，主题={2}' -f $script:Config.Version, $script:Config.Mode, (Get-ThemeDisplayName -Value $script:Config.Preferences.Theme))
Set-ThemeColors -Theme $script:Config.Preferences.Theme
$single = $script:Config.SingleReminder
if ($single.Enabled -and -not $single.Triggered -and -not [string]::IsNullOrWhiteSpace($single.At)) {
    $now = [datetime]::Now
    $when = ConvertTo-SingleReminderDateTime -At $single.At -BaseNow $now
    if ($null -ne $when) {
        if ($single.At -is [string] -and $single.At.Length -eq 5 -and $single.At[2] -eq ':') {
            $script:Config.SingleReminder.At = $when.ToString('o')
        }
    }
}
Save-Config

if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne [System.Threading.ApartmentState]::STA) {
    Show-Toast -Message '请使用 STA 模式启动该工具。'
    Release-SingleInstance
    exit 1
}

try {
    $script:MainForm = Build-MainForm
    [System.Windows.Forms.Application]::Run($script:MainForm)
}
finally {
    Write-AppLog -Event 'Exit' -Message '程序退出'
    Release-SingleInstance
}
