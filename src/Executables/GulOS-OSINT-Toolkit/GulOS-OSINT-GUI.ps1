# GulOS OSINT - Modern WPF GUI Toolkit (loads theme.json)
# PowerShell 5.1 strict, pure ASCII. Localized strings loaded from UTF-8 JSON.

param(
    [switch]$SelfTest,
    [string]$ScreenshotPath = '',
    [string]$PreviewModal = ''
)

$ErrorActionPreference = 'Continue'
$toolkitDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$docsDir = Join-Path $toolkitDir 'docs'
$osintRoot = 'C:\ProgramData\GulOS-OSINT'
$assetsDir = Join-Path $osintRoot 'Assets'
$casesDir = 'C:\OSINT-Cases'
$langFile = Join-Path $assetsDir 'lang.txt'

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

function Get-ThemePath {
    $installed = Join-Path $assetsDir 'theme.json'
    if (Test-Path -LiteralPath $installed) { return $installed }
    return (Join-Path (Split-Path -Path $toolkitDir -Parent) 'GulOS-OSINT-Assets\theme.json')
}

function Load-ThemeHex {
    $tp = Get-ThemePath
    if (-not (Test-Path -LiteralPath $tp)) {
        throw ("theme.json not found: {0}" -f $tp)
    }
    $t = Get-Content -LiteralPath $tp -Raw -Encoding UTF8 | ConvertFrom-Json
    return @{
        Name            = [string]$t.name
        Status          = [string]$t.status
        BgNight         = [string]$t.bgNight
        PanelDark       = [string]$t.panelDark
        BtnSlate        = [string]$t.btnSlate
        BtnHover        = [string]$t.btnHover
        Accent          = [string]$t.accent
        AccentSecondary = [string]$t.accentSecondary
        TextPrimary     = [string]$t.textPrimary
        TextMuted       = [string]$t.textMuted
        BorderSubtle    = '#1A3A50'
        CardBg          = '#0B1E2C'
        CardHover       = '#143349'
        StatusOk        = '#22C55E'
        StatusWarn      = '#F59E0B'
        StatusBad       = '#EF4444'
        BadgeBg         = '#123146'
    }
}

function New-Brush {
    param([string]$Hex)
    $conv = New-Object System.Windows.Media.BrushConverter
    $b = $conv.ConvertFromString($Hex)
    if ($b.CanFreeze) { $b.Freeze() }
    return $b
}

function Get-ToolkitLanguage {
    if (Test-Path -LiteralPath $langFile) {
        $raw = (Get-Content -LiteralPath $langFile -Raw -ErrorAction SilentlyContinue).Trim().ToLowerInvariant()
        if ($raw -in @('en', 'fr')) { return $raw }
    }
    try {
        $ui = (Get-UICulture).TwoLetterISOLanguageName.ToLowerInvariant()
        if ($ui -eq 'fr') { return 'fr' }
    } catch { }
    return 'en'
}

function Load-ToolkitStrings {
    param([string]$Lang)
    $p = Join-Path $toolkitDir ("strings-{0}.json" -f $Lang)
    if (-not (Test-Path -LiteralPath $p)) { $p = Join-Path $toolkitDir 'strings-en.json' }
    return (Get-Content -LiteralPath $p -Raw -Encoding UTF8 | ConvertFrom-Json)
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-OfflineHtmlGuide {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    $html = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
    if ($html -match '(?i)<(link|script|img|iframe)[^>]+(src|href)\s*=\s*["'']https?://') { return $false }
    if ($html -match '(?i)@import\s+url\(\s*["'']?https?://') { return $false }
    return $true
}

$theme = Load-ThemeHex

$xamlText = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="1080" Height="690" MinWidth="960" MinHeight="620"
        WindowStartupLocation="CenterScreen"
        UseLayoutRounding="True"
        SnapsToDevicePixels="True"
        TextOptions.TextFormattingMode="Display"
        FontFamily="Segoe UI"
        Background="__BG__">
  <Window.Resources>
    <Style x:Key="GhostBtn" TargetType="Button">
      <Setter Property="Background" Value="__SLATE__"/>
      <Setter Property="Foreground" Value="__TEXT__"/>
      <Setter Property="BorderBrush" Value="__BORDER__"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="12,6"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="6" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="__HOVER__"/>
                <Setter TargetName="bd" Property="BorderBrush" Value="__ACCENT2__"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Opacity" Value="0.88"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="AccentBtn" TargetType="Button">
      <Setter Property="Background" Value="__ACCENT__"/>
      <Setter Property="Foreground" Value="__BG__"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Padding" Value="14,7"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="6" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="__ACCENT2__"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Opacity" Value="0.9"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="NavBtn" TargetType="Button">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Foreground" Value="__TEXT__"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="HorizontalContentAlignment" Value="Left"/>
      <Setter Property="Padding" Value="14,10"/>
      <Setter Property="Margin" Value="0,0,0,4"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="12.5"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="7" Padding="{TemplateBinding Padding}">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="4"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Border x:Name="ind" Grid.Column="0" CornerRadius="2" Background="Transparent" Margin="0,1,0,1"/>
                <ContentPresenter Grid.Column="1" Margin="10,0,0,0" VerticalAlignment="Center" HorizontalAlignment="Left"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#122B3E"/>
              </Trigger>
              <Trigger Property="Tag" Value="Active">
                <Setter TargetName="bd" Property="Background" Value="#15354C"/>
                <Setter TargetName="ind" Property="Background" Value="__ACCENT__"/>
                <Setter Property="Foreground" Value="__ACCENT2__"/>
                <Setter Property="FontWeight" Value="SemiBold"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Border x:Name="RootSurface" Background="__BG__">
    <Grid>
      <Grid.RowDefinitions>
        <RowDefinition Height="76"/>
        <RowDefinition Height="2"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="40"/>
      </Grid.RowDefinitions>

      <!-- Header -->
      <Border Grid.Row="0" Background="__PANEL__" Padding="22,0">
        <Grid VerticalAlignment="Center">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>

          <Border Grid.Column="0" Width="42" Height="42" CornerRadius="10" Background="#123146" BorderBrush="__BORDER__" BorderThickness="1" Margin="0,0,14,0">
            <Image x:Name="HeaderIcon" Width="28" Height="28" Stretch="Uniform"/>
          </Border>

          <StackPanel Grid.Column="1" VerticalAlignment="Center">
            <StackPanel Orientation="Horizontal">
              <TextBlock x:Name="LblTitle" FontSize="17" FontWeight="Bold" Foreground="__TEXT__" VerticalAlignment="Center"/>
              <Border Background="#123146" BorderBrush="__BORDER__" BorderThickness="1" CornerRadius="10" Padding="8,2" Margin="10,0,0,0" VerticalAlignment="Center">
                <TextBlock x:Name="LblVersion" FontSize="10.5" Foreground="__ACCENT2__" FontWeight="SemiBold"/>
              </Border>
            </StackPanel>
            <TextBlock x:Name="LblSubtitle" FontSize="12" Foreground="__MUTED__" Margin="0,2,0,0"/>
          </StackPanel>

          <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
            <Border x:Name="RoleBadge" CornerRadius="12" Padding="10,5" Margin="0,0,8,0" Background="#123146" BorderBrush="__BORDER__" BorderThickness="1">
              <StackPanel Orientation="Horizontal">
                <Ellipse x:Name="RoleDot" Width="8" Height="8" Margin="0,0,6,0" VerticalAlignment="Center"/>
                <TextBlock x:Name="LblRole" FontSize="11.5" Foreground="__TEXT__" FontWeight="SemiBold" VerticalAlignment="Center"/>
              </StackPanel>
            </Border>
            <Button x:Name="BtnElevate" Style="{StaticResource GhostBtn}" Margin="0,0,8,0" Visibility="Collapsed"/>
            <Button x:Name="BtnLang" Style="{StaticResource GhostBtn}" Margin="0,0,8,0" MinWidth="68"/>
            <Button x:Name="BtnHelpTop" Style="{StaticResource AccentBtn}"/>
          </StackPanel>
        </Grid>
      </Border>

      <!-- Accent bar -->
      <Border Grid.Row="1" Background="__ACCENT__"/>

      <!-- Body -->
      <Grid Grid.Row="2">
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="232"/>
          <ColumnDefinition Width="*"/>
        </Grid.ColumnDefinitions>

        <!-- Sidebar -->
        <Border Grid.Column="0" Background="__PANEL__" BorderBrush="__BORDER__" BorderThickness="0,0,1,0" Padding="14,18,14,14">
          <Grid>
            <Grid.RowDefinitions>
              <RowDefinition Height="Auto"/>
              <RowDefinition Height="*"/>
              <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>

            <StackPanel Grid.Row="0">
              <Button x:Name="NavQuick" Style="{StaticResource NavBtn}"/>
              <Button x:Name="NavOpsec" Style="{StaticResource NavBtn}"/>
              <Button x:Name="NavCase" Style="{StaticResource NavBtn}"/>
              <Button x:Name="NavSys" Style="{StaticResource NavBtn}"/>
            </StackPanel>

            <StackPanel Grid.Row="2">
              <Border Height="1" Background="__BORDER__" Margin="6,0,6,12"/>
              <TextBlock x:Name="LblQuickAccess" FontSize="10" FontWeight="Bold" Foreground="__MUTED__" Margin="10,0,0,8"/>
              <Button x:Name="BtnSideCli" Style="{StaticResource GhostBtn}" HorizontalContentAlignment="Left" Margin="0,0,0,6" Padding="12,8"/>
              <Button x:Name="BtnSideHelp" Style="{StaticResource GhostBtn}" HorizontalContentAlignment="Left" Margin="0,0,0,6" Padding="12,8"/>
              <Button x:Name="BtnSideExit" Style="{StaticResource GhostBtn}" HorizontalContentAlignment="Left" Padding="12,8"/>
            </StackPanel>
          </Grid>
        </Border>

        <!-- Main content -->
        <Grid Grid.Column="1" Margin="24,18,24,16">
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
          </Grid.RowDefinitions>

          <!-- Status Pills Strip -->
          <Border Grid.Row="0" Background="__PANEL__" BorderBrush="__BORDER__" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,18">
            <Grid>
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
              </Grid.ColumnDefinitions>
              <WrapPanel x:Name="StatusPillsPanel" Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center"/>
              <Button x:Name="BtnRefresh" Grid.Column="1" Style="{StaticResource GhostBtn}" Padding="12,5" FontSize="11.5" Margin="8,0,0,0"/>
            </Grid>
          </Border>

          <!-- View Header -->
          <StackPanel Grid.Row="1" Margin="0,0,0,14">
            <TextBlock x:Name="LblViewTitle" FontSize="19" FontWeight="Bold" Foreground="__TEXT__"/>
            <TextBlock x:Name="LblViewSub" FontSize="12.5" Foreground="__MUTED__" Margin="0,3,0,0" TextWrapping="Wrap"/>
          </StackPanel>

          <!-- Cards container -->
          <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
            <StackPanel x:Name="ContentHost" Margin="0,0,0,8">
              <Border x:Name="QuickChecklist" Background="#0E283B" BorderBrush="#1F4A66" BorderThickness="1" CornerRadius="10" Padding="16,12" Margin="0,0,0,14" Visibility="Collapsed">
                <StackPanel>
                  <TextBlock x:Name="LblCheckTitle" FontSize="10.5" FontWeight="Bold" Foreground="__ACCENT__" Margin="0,0,0,6"/>
                  <TextBlock x:Name="LblCheck1" FontSize="12" Foreground="__TEXT__" Margin="0,0,0,3" TextWrapping="Wrap"/>
                  <TextBlock x:Name="LblCheck2" FontSize="12" Foreground="__TEXT__" Margin="0,0,0,3" TextWrapping="Wrap"/>
                  <TextBlock x:Name="LblCheck3" FontSize="12" Foreground="__TEXT__" TextWrapping="Wrap"/>
                </StackPanel>
              </Border>
              <UniformGrid x:Name="CardsGrid" Columns="2" VerticalAlignment="Top" Margin="-6,0,-6,0"/>
            </StackPanel>
          </ScrollViewer>
        </Grid>
      </Grid>

      <!-- Footer Context Bar -->
      <Border Grid.Row="3" Background="__PANEL__" BorderBrush="__BORDER__" BorderThickness="0,1,0,0" Padding="20,0">
        <Grid VerticalAlignment="Center">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <Ellipse Grid.Column="0" Width="7" Height="7" Fill="__ACCENT__" Margin="0,0,10,0" VerticalAlignment="Center"/>
          <TextBlock x:Name="LblFooterHint" Grid.Column="1" FontSize="11.5" Foreground="__MUTED__" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
          <Button x:Name="BtnFooterGuide" Grid.Column="2" Background="Transparent" BorderThickness="0" Foreground="__ACCENT2__" FontSize="11.5" FontWeight="SemiBold" Cursor="Hand" Padding="8,4"/>
        </Grid>
      </Border>
    </Grid>
  </Border>
</Window>
'@

$xamlResolved = $xamlText.
    Replace('__BG__', $theme.BgNight).
    Replace('__PANEL__', $theme.PanelDark).
    Replace('__SLATE__', $theme.BtnSlate).
    Replace('__HOVER__', $theme.BtnHover).
    Replace('__BORDER__', $theme.BorderSubtle).
    Replace('__ACCENT__', $theme.Accent).
    Replace('__ACCENT2__', $theme.AccentSecondary).
    Replace('__TEXT__', $theme.TextPrimary).
    Replace('__MUTED__', $theme.TextMuted)

function Load-WpfWindow {
    param([string]$Xaml)
    $sr = New-Object System.IO.StringReader($Xaml)
    $xr = [System.Xml.XmlReader]::Create($sr)
    try {
        return [Windows.Markup.XamlReader]::Load($xr)
    } finally {
        $xr.Close()
        $sr.Close()
    }
}

$dialogsScript = Join-Path $toolkitDir 'Toolkit-Dialogs.ps1'
if (Test-Path -LiteralPath $dialogsScript) {
    . $dialogsScript
}

if ($SelfTest) {
    $en = Load-ToolkitStrings -Lang 'en'
    $fr = Load-ToolkitStrings -Lang 'fr'
    $enK = @($en.PSObject.Properties.Name | Sort-Object)
    $frK = @($fr.PSObject.Properties.Name | Sort-Object)
    $diff = @(Compare-Object -ReferenceObject $enK -DifferenceObject $frK)
    if ($diff.Count -gt 0) {
        Write-Error ("GUI SelfTest failed: strings-en.json / strings-fr.json parity mismatch ({0})" -f (($diff | ForEach-Object { $_.InputObject }) -join ', '))
        exit 1
    }
    foreach ($pair in @(@{ L = 'en'; O = $en }, @{ L = 'fr'; O = $fr })) {
        foreach ($p in $pair.O.PSObject.Properties) {
            if ([string]::IsNullOrWhiteSpace([string]$p.Value)) {
                Write-Error ("GUI SelfTest failed: empty string '{0}' in strings-{1}.json" -f $p.Name, $pair.L)
                exit 1
            }
        }
    }
    foreach ($langCode in @('fr', 'en')) {
        $guidePath = Join-Path $docsDir ("help-{0}.html" -f $langCode)
        if (-not (Test-OfflineHtmlGuide -Path $guidePath)) {
            Write-Error ("GUI SelfTest failed: missing or non-offline HTML guide: {0}" -f $guidePath)
            exit 1
        }
    }
    $vbsLauncher = Join-Path $toolkitDir 'Launch-OSINT-Toolkit.vbs'
    if (-not (Test-Path -LiteralPath $vbsLauncher)) {
        Write-Error ("GUI SelfTest failed: missing silent launcher: {0}" -f $vbsLauncher)
        exit 1
    }
    if (-not (Get-Command -Name 'Show-OsintKillSwitchDialog' -ErrorAction SilentlyContinue)) {
        Write-Error 'GUI SelfTest failed: Toolkit-Dialogs.ps1 did not load Show-OsintKillSwitchDialog'
        exit 1
    }
    $testWin = Load-WpfWindow -Xaml $xamlResolved
    foreach ($ctrlName in @('RootSurface', 'LblTitle', 'StatusPillsPanel', 'CardsGrid', 'NavQuick', 'NavOpsec', 'NavCase', 'NavSys', 'BtnHelpTop', 'BtnElevate', 'LblFooterHint')) {
        if ($null -eq $testWin.FindName($ctrlName)) {
            Write-Error ("GUI SelfTest failed: missing XAML element '{0}'" -f $ctrlName)
            exit 1
        }
    }
    Write-Output ("OSINT GUI SelfTest OK ({0} keys, theme='{1}', WPF+docs verified)." -f $enK.Count, $theme.Name)
    exit 0
}

function Start-Tool {
    param([string]$ScriptName, [string]$ExtraArgs = '')
    $sp = Join-Path $toolkitDir $ScriptName
    if (-not (Test-Path -LiteralPath $sp)) { return }
    $argLine = ('-NoProfile -ExecutionPolicy Bypass -File "{0}"' -f $sp)
    if (-not [string]::IsNullOrWhiteSpace($ExtraArgs)) { $argLine = "$argLine $ExtraArgs" }
    Start-Process -FilePath 'powershell.exe' -ArgumentList $argLine
}

function Open-HelpGuide {
    $guidePath = Join-Path $docsDir ("help-{0}.html" -f $script:currentLang)
    if (-not (Test-Path -LiteralPath $guidePath)) {
        $guidePath = Join-Path $docsDir 'help-en.html'
    }
    if (Test-Path -LiteralPath $guidePath) {
        Start-Process -FilePath $guidePath
    } else {
        [System.Windows.MessageBox]::Show(("{0} {1}" -f $script:str.msg_help_missing, $guidePath), 'GulOS OSINT', 'OK', 'Information') | Out-Null
    }
}

function Get-QuickStatus {
    $build = '?'; $def = '?'; $tz = '?'; $ks = 'OFF'; $vpn = 'NO'
    try { $build = [string](Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).BuildNumber } catch { }
    try { $def = if ((Get-MpComputerStatus -ErrorAction Stop).RealTimeProtectionEnabled) { 'ON' } else { 'OFF' } } catch { }
    try { $tz = (Get-TimeZone -ErrorAction Stop).Id } catch { }
    try {
        $ksRules = @(Get-NetFirewallRule -DisplayName 'GulOS-OSINT-KS-*' -ErrorAction SilentlyContinue)
        $ks = if ($ksRules.Count -gt 0) { 'ON' } else { 'OFF' }
    } catch { }
    try {
        $vpnUp = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {
            $_.Status -eq 'Up' -and ($_.Name -match '(?i)(WireGuard|Mullvad|Proton|OpenVPN|TAP|TUN|Wintun|NordLynx)' -or $_.InterfaceDescription -match '(?i)(WireGuard|Mullvad|TAP|TUN|Wintun)')
        })
        $vpn = if ($vpnUp.Count -gt 0) { 'YES' } else { 'NO' }
    } catch { }
    return @{ Build = $build; Def = $def; TZ = $tz; KS = $ks; VPN = $vpn }
}

$script:currentLang = Get-ToolkitLanguage
$script:str = Load-ToolkitStrings -Lang $script:currentLang
$script:quick = @{ Build = '...'; Def = '...'; TZ = '...'; KS = '...'; VPN = '...' }
$script:activeTab = 'quick'
$isAdmin = Test-Admin

$window = Load-WpfWindow -Xaml $xamlResolved

$rootSurface      = $window.FindName('RootSurface')
$headerIcon       = $window.FindName('HeaderIcon')
$lblTitle         = $window.FindName('LblTitle')
$lblVersion       = $window.FindName('LblVersion')
$lblSubtitle      = $window.FindName('LblSubtitle')
$roleDot          = $window.FindName('RoleDot')
$lblRole          = $window.FindName('LblRole')
$btnElevate       = $window.FindName('BtnElevate')
$btnLang          = $window.FindName('BtnLang')
$btnHelpTop       = $window.FindName('BtnHelpTop')
$navQuick         = $window.FindName('NavQuick')
$navOpsec         = $window.FindName('NavOpsec')
$navCase          = $window.FindName('NavCase')
$navSys           = $window.FindName('NavSys')
$lblQuickAccess   = $window.FindName('LblQuickAccess')
$btnSideCli       = $window.FindName('BtnSideCli')
$btnSideHelp      = $window.FindName('BtnSideHelp')
$btnSideExit      = $window.FindName('BtnSideExit')
$statusPillsPanel = $window.FindName('StatusPillsPanel')
$btnRefresh       = $window.FindName('BtnRefresh')
$lblViewTitle     = $window.FindName('LblViewTitle')
$lblViewSub       = $window.FindName('LblViewSub')
$quickChecklist   = $window.FindName('QuickChecklist')
$lblCheckTitle    = $window.FindName('LblCheckTitle')
$lblCheck1        = $window.FindName('LblCheck1')
$lblCheck2        = $window.FindName('LblCheck2')
$lblCheck3        = $window.FindName('LblCheck3')
$cardsGrid        = $window.FindName('CardsGrid')
$lblFooterHint    = $window.FindName('LblFooterHint')
$btnFooterGuide   = $window.FindName('BtnFooterGuide')

$iconPath = Join-Path $assetsDir 'icon.ico'
if (-not (Test-Path -LiteralPath $iconPath)) {
    $iconPath = Join-Path (Split-Path -Path $toolkitDir -Parent) 'GulOS-OSINT-Assets\icon.ico'
}
if (Test-Path -LiteralPath $iconPath) {
    try {
        $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
        $bmp.BeginInit()
        $bmp.UriSource = New-Object System.Uri($iconPath)
        $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bmp.EndInit()
        $headerIcon.Source = $bmp
        $window.Icon = $bmp
    } catch { }
}

$brushAccent    = New-Brush $theme.Accent
$brushAccent2   = New-Brush $theme.AccentSecondary
$brushText      = New-Brush $theme.TextPrimary
$brushMuted     = New-Brush $theme.TextMuted
$brushCardBg    = New-Brush $theme.CardBg
$brushCardHover = New-Brush $theme.CardHover
$brushBorder    = New-Brush $theme.BorderSubtle
$brushBadgeBg   = New-Brush $theme.BadgeBg
$brushOk        = New-Brush $theme.StatusOk
$brushWarn      = New-Brush $theme.StatusWarn

function New-StatusPill {
    param([string]$Label, [string]$Value, [string]$ColorHex)
    $b = New-Object System.Windows.Controls.Border
    $b.Background = $brushBadgeBg
    $b.BorderBrush = $brushBorder
    $b.BorderThickness = New-Object System.Windows.Thickness(1)
    $b.CornerRadius = New-Object System.Windows.CornerRadius(11)
    $b.Padding = New-Object System.Windows.Thickness(9, 4, 9, 4)
    $b.Margin = New-Object System.Windows.Thickness(0, 2, 8, 2)

    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'

    $dot = New-Object System.Windows.Shapes.Ellipse
    $dot.Width = 7
    $dot.Height = 7
    $dot.Fill = New-Brush $ColorHex
    $dot.Margin = New-Object System.Windows.Thickness(0, 0, 6, 0)
    $dot.VerticalAlignment = 'Center'

    $tLbl = New-Object System.Windows.Controls.TextBlock
    $tLbl.Text = ($Label + ': ')
    $tLbl.FontSize = 11.2
    $tLbl.Foreground = $brushMuted
    $tLbl.VerticalAlignment = 'Center'

    $tVal = New-Object System.Windows.Controls.TextBlock
    $tVal.Text = $Value
    $tVal.FontSize = 11.2
    $tVal.FontWeight = 'SemiBold'
    $tVal.Foreground = $brushText
    $tVal.VerticalAlignment = 'Center'

    [void]$sp.Children.Add($dot)
    [void]$sp.Children.Add($tLbl)
    [void]$sp.Children.Add($tVal)
    $b.Child = $sp
    return $b
}

function Render-StatusPills {
    $s = $script:str
    $q = $script:quick
    $statusPillsPanel.Children.Clear()

    $vpnVal = if ($q.VPN -eq 'YES') { $s.val_active } elseif ($q.VPN -eq 'NO') { $s.val_inactive } else { '...' }
    $vpnClr = if ($q.VPN -eq 'YES') { $theme.StatusOk } elseif ($q.VPN -eq 'NO') { $theme.StatusWarn } else { $theme.TextMuted }

    $ksVal = if ($q.KS -eq 'ON') { $s.val_active } elseif ($q.KS -eq 'OFF') { $s.val_inactive } else { '...' }
    $ksClr = if ($q.KS -eq 'ON') { $theme.StatusOk } else { $theme.TextMuted }

    $defVal = if ($q.Def -eq 'ON') { $s.val_protected } elseif ($q.Def -eq 'OFF') { $s.val_disabled } else { '...' }
    $defClr = if ($q.Def -eq 'ON') { $theme.StatusOk } elseif ($q.Def -eq 'OFF') { $theme.StatusBad } else { $theme.TextMuted }

    $tzVal = if ($q.TZ -eq 'UTC') { $s.val_utc } elseif ($q.TZ -eq '...' -or $q.TZ -eq '?') { $q.TZ } else { $s.val_local }
    $tzClr = if ($q.TZ -eq 'UTC') { $theme.Accent } else { $theme.TextMuted }

    [void]$statusPillsPanel.Children.Add((New-StatusPill -Label $s.pill_vpn -Value $vpnVal -ColorHex $vpnClr))
    [void]$statusPillsPanel.Children.Add((New-StatusPill -Label $s.pill_ks -Value $ksVal -ColorHex $ksClr))
    [void]$statusPillsPanel.Children.Add((New-StatusPill -Label $s.pill_defender -Value $defVal -ColorHex $defClr))
    [void]$statusPillsPanel.Children.Add((New-StatusPill -Label $s.pill_tz -Value $tzVal -ColorHex $tzClr))
    [void]$statusPillsPanel.Children.Add((New-StatusPill -Label $s.pill_build -Value $q.Build -ColorHex $theme.AccentSecondary))
}

function Refresh-StatusPillsNow {
    $script:quick = Get-QuickStatus
    Render-StatusPills
}

function New-ActionCard {
    param(
        [string]$Title,
        [string]$Desc,
        [string]$Badge,
        [string]$BadgeColor,
        [string]$Tip,
        [bool]$Primary,
        [scriptblock]$OnClick
    )
    $btn = New-Object System.Windows.Controls.Button
    $btn.Margin = New-Object System.Windows.Thickness(6, 0, 6, 12)
    $btn.Padding = New-Object System.Windows.Thickness(0)
    $btn.BorderThickness = New-Object System.Windows.Thickness(0)
    $btn.Background = [System.Windows.Media.Brushes]::Transparent
    $btn.Cursor = [System.Windows.Input.Cursors]::Hand
    $btn.HorizontalContentAlignment = 'Stretch'
    $btn.VerticalContentAlignment = 'Stretch'
    $btn.MinHeight = 90

    $card = New-Object System.Windows.Controls.Border
    $card.Background = $brushCardBg
    $card.BorderBrush = if ($Primary) { $brushAccent } else { $brushBorder }
    $card.BorderThickness = New-Object System.Windows.Thickness($(if ($Primary) { 1.5 } else { 1 }))
    $card.CornerRadius = New-Object System.Windows.CornerRadius(10)
    $card.Padding = New-Object System.Windows.Thickness(16, 13, 16, 13)

    $stack = New-Object System.Windows.Controls.StackPanel

    $topGrid = New-Object System.Windows.Controls.Grid
    $c0 = New-Object System.Windows.Controls.ColumnDefinition
    $c0.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
    $c1 = New-Object System.Windows.Controls.ColumnDefinition
    $c1.Width = [System.Windows.GridLength]::Auto
    [void]$topGrid.ColumnDefinitions.Add($c0)
    [void]$topGrid.ColumnDefinitions.Add($c1)

    $tTitle = New-Object System.Windows.Controls.TextBlock
    $tTitle.Text = $Title
    $tTitle.FontSize = 13.2
    $tTitle.FontWeight = 'SemiBold'
    $tTitle.Foreground = $brushText
    $tTitle.TextWrapping = 'Wrap'
    $tTitle.VerticalAlignment = 'Center'
    [System.Windows.Controls.Grid]::SetColumn($tTitle, 0)
    [void]$topGrid.Children.Add($tTitle)

    $badgeBorder = New-Object System.Windows.Controls.Border
    $badgeBorder.Background = $brushBadgeBg
    $badgeBorder.BorderBrush = New-Brush $BadgeColor
    $badgeBorder.BorderThickness = New-Object System.Windows.Thickness(1)
    $badgeBorder.CornerRadius = New-Object System.Windows.CornerRadius(9)
    $badgeBorder.Padding = New-Object System.Windows.Thickness(8, 2, 8, 2)
    $badgeBorder.Margin = New-Object System.Windows.Thickness(10, 0, 0, 0)
    $badgeBorder.VerticalAlignment = 'Center'
    [System.Windows.Controls.Grid]::SetColumn($badgeBorder, 1)

    $tBadge = New-Object System.Windows.Controls.TextBlock
    $tBadge.Text = $Badge
    $tBadge.FontSize = 10
    $tBadge.FontWeight = 'SemiBold'
    $tBadge.Foreground = New-Brush $BadgeColor
    $badgeBorder.Child = $tBadge
    [void]$topGrid.Children.Add($badgeBorder)

    $tDesc = New-Object System.Windows.Controls.TextBlock
    $tDesc.Text = $Desc
    $tDesc.FontSize = 11.5
    $tDesc.Foreground = $brushMuted
    $tDesc.TextWrapping = 'Wrap'
    $tDesc.Margin = New-Object System.Windows.Thickness(0, 7, 0, 0)

    [void]$stack.Children.Add($topGrid)
    [void]$stack.Children.Add($tDesc)
    $card.Child = $stack
    $btn.Content = $card

    $templateXaml = @'
<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" TargetType="Button">
  <ContentPresenter/>
</ControlTemplate>
'@
    $btn.Template = [Windows.Markup.XamlReader]::Parse($templateXaml)

    $hoverCard = $card
    $hoverPrimary = $Primary
    $hoverTip = $Tip
    $btn.Add_MouseEnter({
        $hoverCard.Background = $brushCardHover
        $hoverCard.BorderBrush = $brushAccent2
        $lblFooterHint.Text = $hoverTip
    }.GetNewClosure())
    $btn.Add_MouseLeave({
        $hoverCard.Background = $brushCardBg
        $hoverCard.BorderBrush = if ($hoverPrimary) { $brushAccent } else { $brushBorder }
        $lblFooterHint.Text = $script:str.footer_hint_default
    }.GetNewClosure())
    $btn.Add_Click($OnClick)
    return $btn
}

function Get-CardCatalog {
    $s = $script:str
    $ok = $theme.StatusOk
    $warn = $theme.StatusWarn
    $bad = $theme.StatusBad
    $acc = $theme.Accent
    $acc2 = $theme.AccentSecondary
    return @{
        audit = @{ Title = $s.btn_audit; Desc = $s.desc_audit; Badge = $s.badge_readonly; Color = $ok; Tip = $s.tip_audit; Primary = $true; Action = {
            [void](Show-OsintAuditDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str -Mode 'Offline')
        } }
        online = @{ Title = $s.btn_audit_online; Desc = $s.desc_audit_online; Badge = $s.badge_online; Color = $warn; Tip = $s.tip_audit_online; Primary = $false; Action = {
            [void](Show-OsintAuditDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str -Mode 'Online')
        } }
        mac = @{ Title = $s.btn_mac; Desc = $s.desc_mac; Badge = $s.badge_admin; Color = $acc2; Tip = $s.tip_mac; Primary = $false; Action = {
            if (Show-OsintMacDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str) { Refresh-StatusPillsNow }
        } }
        killswitch = @{ Title = $s.btn_killswitch; Desc = $s.desc_killswitch; Badge = $s.badge_admin; Color = $bad; Tip = $s.tip_killswitch; Primary = $false; Action = {
            if (Show-OsintKillSwitchDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str) { Refresh-StatusPillsNow }
        } }
        netharden = @{ Title = $s.btn_netharden; Desc = $s.desc_netharden; Badge = $s.badge_admin; Color = $acc2; Tip = $s.tip_netharden; Primary = $false; Action = {
            if (Show-OsintNetHardenDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str) { Refresh-StatusPillsNow }
        } }
        tz = @{ Title = $s.btn_tz; Desc = $s.desc_tz; Badge = $s.badge_admin; Color = $acc2; Tip = $s.tip_tz; Primary = $false; Action = {
            if (Show-OsintTimezoneDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str) { Refresh-StatusPillsNow }
        } }
        case = @{ Title = $s.btn_case; Desc = $s.desc_case; Badge = $s.badge_case; Color = $acc; Tip = $s.tip_case; Primary = $true; Action = {
            [void](Show-OsintCaseDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str)
        } }
        metadata = @{ Title = $s.btn_metadata; Desc = $s.desc_metadata; Badge = $s.badge_readonly; Color = $ok; Tip = $s.tip_metadata; Primary = $false; Action = {
            [void](Show-OsintMetadataDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str)
        } }
        browser = @{ Title = $s.btn_browser; Desc = $s.desc_browser; Badge = $s.badge_isolated; Color = $acc; Tip = $s.tip_browser; Primary = $false; Action = {
            [void](Show-OsintBrowserDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str)
        } }
        traces = @{ Title = $s.btn_traces; Desc = $s.desc_traces; Badge = $s.badge_cleanup; Color = $warn; Tip = $s.tip_traces; Primary = $false; Action = {
            [void](Show-OsintTracesDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str)
        } }
        pyenv = @{ Title = $s.btn_pyenv; Desc = $s.desc_pyenv; Badge = $s.badge_tools; Color = $acc2; Tip = $s.tip_pyenv; Primary = $false; Action = {
            [void](Show-OsintPythonDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str)
        } }
        apps = @{ Title = $s.btn_apps; Desc = $s.desc_apps; Badge = $s.badge_apps; Color = $acc; Tip = $s.tip_apps; Primary = $true; Action = {
            if (Show-OsintAppsDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str) { Refresh-StatusPillsNow }
        } }
        drift = @{ Title = $s.btn_drift; Desc = $s.desc_drift; Badge = $s.badge_readonly; Color = $ok; Tip = $s.tip_drift; Primary = $false; Action = {
            if (Show-OsintAuditDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str -Mode 'Drift') { Refresh-StatusPillsNow }
        } }
        branding = @{ Title = $s.btn_branding; Desc = $s.desc_branding; Badge = $s.badge_appearance; Color = $acc2; Tip = $s.tip_branding; Primary = $false; Action = {
            [void](Show-OsintBrandingDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str)
        } }
        restore = @{ Title = $s.btn_restore; Desc = $s.desc_restore; Badge = $s.badge_recovery; Color = $warn; Tip = $s.tip_restore; Primary = $false; Action = {
            if (Show-OsintRestoreDialog -Owner $window -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str) { Refresh-StatusPillsNow }
        } }
        cases_dir = @{ Title = $s.btn_cases_dir; Desc = $s.desc_cases_dir; Badge = $s.badge_folder; Color = $acc2; Tip = $s.tip_cases_dir; Primary = $false; Action = {
            if (-not (Test-Path -LiteralPath $casesDir)) { New-Item -ItemType Directory -Path $casesDir -Force | Out-Null }
            Start-Process explorer.exe -ArgumentList $casesDir
        } }
        logs_dir = @{ Title = $s.btn_logs_dir; Desc = $s.desc_logs_dir; Badge = $s.badge_folder; Color = $acc2; Tip = $s.tip_logs_dir; Primary = $false; Action = {
            if (Test-Path -LiteralPath $osintRoot) { Start-Process explorer.exe -ArgumentList $osintRoot }
            else { [System.Windows.MessageBox]::Show(("{0} {1}" -f $script:str.msg_dir_missing, $osintRoot), 'GulOS OSINT', 'OK', 'Information') | Out-Null }
        } }
    }
}

function Render-View {
    $s = $script:str
    $cat = Get-CardCatalog

    $navQuick.Tag = if ($script:activeTab -eq 'quick') { 'Active' } else { '' }
    $navOpsec.Tag = if ($script:activeTab -eq 'opsec') { 'Active' } else { '' }
    $navCase.Tag  = if ($script:activeTab -eq 'case')  { 'Active' } else { '' }
    $navSys.Tag   = if ($script:activeTab -eq 'sys')   { 'Active' } else { '' }

    $cardsGrid.Children.Clear()
    $keys = @()
    switch ($script:activeTab) {
        'quick' {
            $lblViewTitle.Text = $s.view_quick_title
            $lblViewSub.Text = $s.view_quick_sub
            $quickChecklist.Visibility = 'Visible'
            $keys = @('audit', 'case', 'browser', 'killswitch')
        }
        'opsec' {
            $lblViewTitle.Text = $s.view_opsec_title
            $lblViewSub.Text = $s.view_opsec_sub
            $quickChecklist.Visibility = 'Collapsed'
            $keys = @('audit', 'online', 'mac', 'killswitch', 'netharden', 'tz')
        }
        'case' {
            $lblViewTitle.Text = $s.view_case_title
            $lblViewSub.Text = $s.view_case_sub
            $quickChecklist.Visibility = 'Collapsed'
            $keys = @('case', 'metadata', 'browser', 'traces', 'pyenv', 'cases_dir')
        }
        'sys' {
            $lblViewTitle.Text = $s.view_sys_title
            $lblViewSub.Text = $s.view_sys_sub
            $quickChecklist.Visibility = 'Collapsed'
            $keys = @('apps', 'drift', 'branding', 'restore', 'logs_dir', 'cases_dir')
        }
    }
    foreach ($k in $keys) {
        $d = $cat[$k]
        $cardBtn = New-ActionCard -Title $d.Title -Desc $d.Desc -Badge $d.Badge -BadgeColor $d.Color -Tip $d.Tip -Primary $d.Primary -OnClick $d.Action
        [void]$cardsGrid.Children.Add($cardBtn)
    }
}

function Update-AllText {
    $s = $script:str
    $window.Title = $s.app_title
    $lblTitle.Text = ($s.app_title -replace '\s+v\d+\.\d+\.\d+$', '')
    $lblVersion.Text = $s.version_badge
    $lblSubtitle.Text = $s.subtitle
    $lblRole.Text = if ($isAdmin) { $s.admin_ok } else { $s.admin_no }
    $roleDot.Fill = if ($isAdmin) { $brushOk } else { $brushWarn }
    $btnElevate.Content = $s.btn_elevate
    $btnElevate.Visibility = if ($isAdmin) { 'Collapsed' } else { 'Visible' }
    $btnLang.Content = $(if ($script:currentLang -eq 'fr') { 'FR | EN' } else { 'EN | FR' })
    $btnHelpTop.Content = $s.btn_help
    $navQuick.Content = $s.nav_quick
    $navOpsec.Content = $s.nav_opsec
    $navCase.Content = $s.nav_case
    $navSys.Content = $s.nav_sys
    $lblQuickAccess.Text = $s.nav_tools_label
    $btnSideCli.Content = $s.btn_cli
    $btnSideHelp.Content = $s.btn_help
    $btnSideExit.Content = $s.btn_exit
    $btnRefresh.Content = $s.btn_refresh
    $lblCheckTitle.Text = $s.quick_steps_title
    $lblCheck1.Text = $s.quick_step_1
    $lblCheck2.Text = $s.quick_step_2
    $lblCheck3.Text = $s.quick_step_3
    $lblFooterHint.Text = $s.footer_hint_default
    $btnFooterGuide.Content = $s.footer_open_guide
    Render-StatusPills
    Render-View
}

$navQuick.Add_Click({ $script:activeTab = 'quick'; Render-View })
$navOpsec.Add_Click({ $script:activeTab = 'opsec'; Render-View })
$navCase.Add_Click({ $script:activeTab = 'case'; Render-View })
$navSys.Add_Click({ $script:activeTab = 'sys'; Render-View })
$btnSideCli.Add_Click({ Start-Tool 'GulOS-OSINT-CLI.ps1' })
$btnElevate.Add_Click({
    try {
        $selfPath = $PSCommandPath
        if ([string]::IsNullOrWhiteSpace($selfPath)) { $selfPath = Join-Path $toolkitDir 'GulOS-OSINT-GUI.ps1' }
        $argsLine = ('-STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"' -f $selfPath)
        Start-Process -FilePath 'powershell.exe' -ArgumentList $argsLine -Verb RunAs -ErrorAction Stop
        $window.Close()
    } catch { }
})
$btnElevate.Add_MouseEnter({ $lblFooterHint.Text = $script:str.tip_elevate })
$btnElevate.Add_MouseLeave({ $lblFooterHint.Text = $script:str.footer_hint_default })
$btnSideHelp.Add_Click({ Open-HelpGuide })
$btnHelpTop.Add_Click({ Open-HelpGuide })
$btnFooterGuide.Add_Click({ Open-HelpGuide })
$btnSideExit.Add_Click({ $window.Close() })
$btnRefresh.Add_Click({
    $btnRefresh.IsEnabled = $false
    Refresh-StatusPillsNow
    $btnRefresh.IsEnabled = $true
})
$btnLang.Add_Click({
    $script:currentLang = if ($script:currentLang -eq 'fr') { 'en' } else { 'fr' }
    $script:str = Load-ToolkitStrings -Lang $script:currentLang
    if ($isAdmin) {
        if (-not (Test-Path -LiteralPath $assetsDir)) { New-Item -ItemType Directory -Path $assetsDir -Force | Out-Null }
        Set-Content -LiteralPath $langFile -Value $script:currentLang -Encoding ASCII -NoNewline -ErrorAction SilentlyContinue
    }
    Update-AllText
})

$btnSideCli.Add_MouseEnter({ $lblFooterHint.Text = $script:str.tip_cli })
$btnSideCli.Add_MouseLeave({ $lblFooterHint.Text = $script:str.footer_hint_default })
$btnSideHelp.Add_MouseEnter({ $lblFooterHint.Text = $script:str.tip_help })
$btnSideHelp.Add_MouseLeave({ $lblFooterHint.Text = $script:str.footer_hint_default })
$btnHelpTop.Add_MouseEnter({ $lblFooterHint.Text = $script:str.tip_help })
$btnHelpTop.Add_MouseLeave({ $lblFooterHint.Text = $script:str.footer_hint_default })

Update-AllText

if (-not [string]::IsNullOrWhiteSpace($PreviewModal) -and -not [string]::IsNullOrWhiteSpace($ScreenshotPath)) {
    switch ($PreviewModal.ToLowerInvariant()) {
        'killswitch' { [void](Show-OsintKillSwitchDialog -Owner $null -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str -PreviewPath $ScreenshotPath) }
        'apps'       { [void](Show-OsintAppsDialog -Owner $null -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str -PreviewPath $ScreenshotPath) }
        'case'       { [void](Show-OsintCaseDialog -Owner $null -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str -PreviewPath $ScreenshotPath) }
        'mac'        { [void](Show-OsintMacDialog -Owner $null -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str -PreviewPath $ScreenshotPath) }
        'netharden'  { [void](Show-OsintNetHardenDialog -Owner $null -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str -PreviewPath $ScreenshotPath) }
        'python'     { [void](Show-OsintPythonDialog -Owner $null -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str -PreviewPath $ScreenshotPath) }
        default      { [void](Show-OsintKillSwitchDialog -Owner $null -ToolkitDir $toolkitDir -Theme $theme -Strings $script:str -PreviewPath $ScreenshotPath) }
    }
    exit 0
}

if (-not [string]::IsNullOrWhiteSpace($ScreenshotPath)) {
    Refresh-StatusPillsNow
    $window.WindowStartupLocation = 'Manual'
    $window.Left = -20000
    $window.Top = -20000
    $window.ShowInTaskbar = $false
    $window.Show()
    $window.UpdateLayout()
    $w = [int][Math]::Ceiling($rootSurface.ActualWidth)
    $h = [int][Math]::Ceiling($rootSurface.ActualHeight)
    if ($w -le 0) { $w = 1080 }
    if ($h -le 0) { $h = 690 }
    $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($w, $h, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($rootSurface)
    $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    $parent = Split-Path -Path $ScreenshotPath -Parent
    if (-not [string]::IsNullOrWhiteSpace($parent) -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $fs = [System.IO.File]::Open($ScreenshotPath, [System.IO.FileMode]::Create)
    try { $enc.Save($fs) } finally { $fs.Close() }
    $window.Close()
    Write-Output ("SCREENSHOT_SAVED={0} ({1}x{2})" -f $ScreenshotPath, $w, $h)
    exit 0
}

$window.Add_ContentRendered({
    $window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [Action]{
        Refresh-StatusPillsNow
    }) | Out-Null
})

[void]$window.ShowDialog()
