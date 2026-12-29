# GulOS Lite Toolkit - Native WPF NoConsole GUI
# PowerShell 5.1 strict, pure ASCII. Slate & Mint/Emerald theme.

param(
    [ValidateSet('', 'fr', 'en')]
    [string]$Lang = '',
    [switch]$SelfTest,
    [string]$PreviewOut = '',
    [string]$PreviewModal = ''
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'Toolkit-Common.ps1')
. (Join-Path $scriptDir 'Toolkit-Dialogs.ps1')

function New-LiteBrush {
    param([string]$Hex)
    $conv = New-Object System.Windows.Media.BrushConverter
    return [System.Windows.Media.Brush]$conv.ConvertFromString($Hex)
}

$activeLang = if ($Lang) { $Lang } else { Get-LiteLang }
$script:str = Get-LiteStrings -Lang $activeLang
$script:theme = Get-LiteTheme
$script:ver = Get-LiteVersion
$script:isAdmin = Test-LiteIsAdmin

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="GulOS Lite Toolkit" Width="980" Height="640" MinWidth="820" MinHeight="540"
        Background="#0F1419" WindowStartupLocation="CenterScreen">
  <Window.Resources>
    <Style TargetType="TabItem">
      <Setter Property="Foreground" Value="#94A3B8"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="16,9"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TabItem">
            <Border x:Name="Bd" Background="Transparent" BorderThickness="0,0,0,2" BorderBrush="Transparent" Margin="0,0,6,0" Padding="{TemplateBinding Padding}">
              <ContentPresenter ContentSource="Header" VerticalAlignment="Center" HorizontalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="Bd" Property="BorderBrush" Value="#34D399"/>
                <Setter Property="Foreground" Value="#F1F5F9"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter Property="Foreground" Value="#A7F3D0"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Grid Margin="20">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <!-- Header -->
    <DockPanel Grid.Row="0" Margin="0,0,0,14">
      <StackPanel Orientation="Horizontal" DockPanel.Dock="Left" VerticalAlignment="Center">
        <Image x:Name="ImgBrandIcon" Width="42" Height="42" Margin="0,0,12,0" VerticalAlignment="Center" RenderOptions.BitmapScalingMode="HighQuality" Visibility="Collapsed"/>
        <StackPanel Orientation="Vertical" VerticalAlignment="Center">
          <StackPanel Orientation="Horizontal">
            <TextBlock x:Name="TxtTitle" Text="GulOS Lite Toolkit" FontSize="22" FontWeight="Bold" Foreground="#F1F5F9"/>
            <Border Background="#182028" BorderBrush="#34D399" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="10,4,0,4" VerticalAlignment="Center">
              <TextBlock x:Name="TxtVersion" Text="v0.1.0" FontSize="11" FontWeight="SemiBold" Foreground="#34D399"/>
            </Border>
            <Border x:Name="BadgeAdmin" Background="#163026" BorderBrush="#34D399" BorderThickness="1" CornerRadius="4" Padding="7,2" Margin="8,4,0,4" VerticalAlignment="Center">
              <TextBlock x:Name="TxtAdminBadge" Text="ADMIN" FontSize="10.5" FontWeight="Bold" Foreground="#A7F3D0"/>
            </Border>
          </StackPanel>
          <TextBlock x:Name="TxtSubtitle" Text="" FontSize="12.5" Foreground="#94A3B8" Margin="0,2,0,0"/>
        </StackPanel>
      </StackPanel>

      <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" HorizontalAlignment="Right" VerticalAlignment="Center">
        <Button x:Name="BtnElevate" Content="Relaunch as Admin" Margin="0,0,8,0" Padding="11,6" Background="#3F2B0D" Foreground="#FDE68A" BorderBrush="#F59E0B" BorderThickness="1" Cursor="Hand"/>
        <Button x:Name="BtnLang" Content="EN" Margin="0,0,8,0" Padding="10,6" Background="#182028" Foreground="#A7F3D0" BorderBrush="#2A3947" BorderThickness="1" Cursor="Hand"/>
        <Button x:Name="BtnHelp" Content="Guide" Margin="0,0,8,0" Padding="11,6" Background="#182028" Foreground="#F1F5F9" BorderBrush="#2A3947" BorderThickness="1" Cursor="Hand"/>
        <Button x:Name="BtnRefresh" Content="Refresh" Padding="11,6" Background="#22303C" Foreground="#F1F5F9" BorderBrush="#2A3947" BorderThickness="1" Cursor="Hand"/>
      </StackPanel>
    </DockPanel>

    <!-- Status Pills -->
    <UniformGrid Grid.Row="1" Columns="4" Margin="0,0,0,14">
      <Border Background="#182028" BorderBrush="#2A3947" BorderThickness="1" CornerRadius="8" Padding="12,9" Margin="0,0,8,0">
        <StackPanel>
          <TextBlock x:Name="LblDefender" Text="Defender" FontSize="11" Foreground="#94A3B8"/>
          <TextBlock x:Name="ValDefender" Text="..." FontSize="14" FontWeight="Bold" Foreground="#34D399" Margin="0,2,0,0"/>
        </StackPanel>
      </Border>
      <Border Background="#182028" BorderBrush="#2A3947" BorderThickness="1" CornerRadius="8" Padding="12,9" Margin="0,0,8,0">
        <StackPanel>
          <TextBlock x:Name="LblRam" Text="RAM" FontSize="11" Foreground="#94A3B8"/>
          <TextBlock x:Name="ValRam" Text="..." FontSize="14" FontWeight="Bold" Foreground="#F1F5F9" Margin="0,2,0,0"/>
        </StackPanel>
      </Border>
      <Border Background="#182028" BorderBrush="#2A3947" BorderThickness="1" CornerRadius="8" Padding="12,9" Margin="0,0,8,0">
        <StackPanel>
          <TextBlock x:Name="LblDisk" Text="Free C:" FontSize="11" Foreground="#94A3B8"/>
          <TextBlock x:Name="ValDisk" Text="..." FontSize="14" FontWeight="Bold" Foreground="#A7F3D0" Margin="0,2,0,0"/>
        </StackPanel>
      </Border>
      <Border Background="#182028" BorderBrush="#2A3947" BorderThickness="1" CornerRadius="8" Padding="12,9">
        <StackPanel>
          <TextBlock x:Name="LblOS" Text="OS" FontSize="11" Foreground="#94A3B8"/>
          <TextBlock x:Name="ValOS" Text="..." FontSize="14" FontWeight="Bold" Foreground="#F1F5F9" Margin="0,2,0,0"/>
        </StackPanel>
      </Border>
    </UniformGrid>

    <!-- Main Tabs -->
    <TabControl Grid.Row="2" Background="Transparent" BorderThickness="0">
      <TabItem x:Name="TabQuick" Header="Quick Start">
        <StackPanel Margin="0,12,0,0">
          <TextBlock x:Name="IntroQuick" FontSize="12.5" Foreground="#94A3B8" Margin="0,0,0,12"/>
          <WrapPanel x:Name="PanelQuick"/>
        </StackPanel>
      </TabItem>
      <TabItem x:Name="TabDiag" Header="Diagnostics &amp; Storage">
        <StackPanel Margin="0,12,0,0">
          <TextBlock x:Name="IntroDiag" FontSize="12.5" Foreground="#94A3B8" Margin="0,0,0,12"/>
          <WrapPanel x:Name="PanelDiag"/>
        </StackPanel>
      </TabItem>
      <TabItem x:Name="TabPerf" Header="Performance &amp; Services">
        <StackPanel Margin="0,12,0,0">
          <TextBlock x:Name="IntroPerf" FontSize="12.5" Foreground="#94A3B8" Margin="0,0,0,12"/>
          <WrapPanel x:Name="PanelPerf"/>
        </StackPanel>
      </TabItem>
      <TabItem x:Name="TabApps" Header="Apps &amp; Tools">
        <StackPanel Margin="0,12,0,0">
          <TextBlock x:Name="IntroApps" FontSize="12.5" Foreground="#94A3B8" Margin="0,0,0,12"/>
          <WrapPanel x:Name="PanelApps"/>
        </StackPanel>
      </TabItem>
    </TabControl>

    <!-- Footer -->
    <DockPanel Grid.Row="3" Margin="0,10,0,0">
      <TextBlock x:Name="TxtFooter" Text="GuloLab  -  Zero security compromises  -  NoConsole WPF" FontSize="11" Foreground="#94A3B8" VerticalAlignment="Center"/>
      <TextBlock Text="github.com/GuloLab/GulOS-Windows" FontSize="11" Foreground="#34D399" DockPanel.Dock="Right" HorizontalAlignment="Right" VerticalAlignment="Center"/>
    </DockPanel>
  </Grid>
</Window>
'@

$reader = New-Object System.Xml.XmlNodeReader([xml]$xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)

$ImgBrandIcon  = $window.FindName('ImgBrandIcon')
$TxtTitle      = $window.FindName('TxtTitle')
$TxtVersion    = $window.FindName('TxtVersion')
$BadgeAdmin    = $window.FindName('BadgeAdmin')
$TxtAdminBadge = $window.FindName('TxtAdminBadge')
$TxtSubtitle   = $window.FindName('TxtSubtitle')
$BtnElevate    = $window.FindName('BtnElevate')
$BtnLang       = $window.FindName('BtnLang')
$BtnHelp       = $window.FindName('BtnHelp')
$BtnRefresh    = $window.FindName('BtnRefresh')
$LblDefender   = $window.FindName('LblDefender')
$ValDefender   = $window.FindName('ValDefender')
$LblRam        = $window.FindName('LblRam')
$ValRam        = $window.FindName('ValRam')
$LblDisk       = $window.FindName('LblDisk')
$ValDisk       = $window.FindName('ValDisk')
$LblOS         = $window.FindName('LblOS')
$ValOS         = $window.FindName('ValOS')
$TabQuick      = $window.FindName('TabQuick')
$TabDiag       = $window.FindName('TabDiag')
$TabPerf       = $window.FindName('TabPerf')
$TabApps       = $window.FindName('TabApps')
$IntroQuick    = $window.FindName('IntroQuick')
$IntroDiag     = $window.FindName('IntroDiag')
$IntroPerf     = $window.FindName('IntroPerf')
$IntroApps     = $window.FindName('IntroApps')
$PanelQuick    = $window.FindName('PanelQuick')
$PanelDiag     = $window.FindName('PanelDiag')
$PanelPerf     = $window.FindName('PanelPerf')
$PanelApps     = $window.FindName('PanelApps')

$window.Title = $script:str.app_title
$TxtTitle.Text = $script:str.app_title
try {
    $icoPath = Join-Path (Get-LiteAssetsPath) 'icon.ico'
    if (Test-Path -LiteralPath $icoPath) {
        $icoUri = New-Object System.Uri($icoPath)
        $decoder = [System.Windows.Media.Imaging.BitmapDecoder]::Create(
            $icoUri,
            [System.Windows.Media.Imaging.BitmapCreateOptions]::None,
            [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        )
        $bestFrame = $decoder.Frames | Sort-Object -Property PixelWidth -Descending | Select-Object -First 1
        if ($null -ne $bestFrame) {
            $bestFrame.Freeze()
            $window.Icon = $bestFrame
            if ($null -ne $ImgBrandIcon) {
                $ImgBrandIcon.Source = $bestFrame
                $ImgBrandIcon.Visibility = [System.Windows.Visibility]::Visible
            }
        }
    }
} catch { }
$TxtVersion.Text = ("v{0}" -f $script:ver)
$TxtSubtitle.Text = $script:str.app_subtitle
$BtnElevate.Content = $script:str.btn_elevate
$BtnElevate.Visibility = if ($script:isAdmin) { [System.Windows.Visibility]::Collapsed } else { [System.Windows.Visibility]::Visible }
$TxtAdminBadge.Text = if ($script:isAdmin) { $script:str.badge_admin_ok } else { $script:str.badge_admin_no }
if (-not $script:isAdmin) {
    $BadgeAdmin.Background = New-LiteBrush '#3F2B0D'
    $BadgeAdmin.BorderBrush = New-LiteBrush $script:theme.StatusWarn
    $TxtAdminBadge.Foreground = New-LiteBrush '#FDE68A'
}
$BtnLang.Content = if ($activeLang -eq 'fr') { 'EN' } else { 'FR' }
$BtnHelp.Content = $script:str.btn_help
$BtnRefresh.Content = $script:str.btn_refresh
$LblDefender.Text = $script:str.pill_defender
$LblRam.Text = $script:str.pill_ram
$LblDisk.Text = $script:str.pill_disk
$LblOS.Text = $script:str.pill_os
$TabQuick.Header = $script:str.tab_quick
$TabDiag.Header = $script:str.tab_diag
$TabPerf.Header = $script:str.tab_perf
$TabApps.Header = $script:str.tab_apps
$IntroQuick.Text = $script:str.sec_quick_intro
$IntroDiag.Text = $script:str.sec_diag_intro
$IntroPerf.Text = $script:str.sec_perf_intro
$IntroApps.Text = $script:str.sec_apps_intro

function New-LiteCard {
    param(
        [string]$Title,
        [string]$Description,
        [string]$ModalId,
        [bool]$Highlight = $false
    )
    $btn = New-Object System.Windows.Controls.Button
    $btn.Width = 286
    $btn.Height = 104
    $btn.Margin = New-Object System.Windows.Thickness(0, 0, 14, 14)
    $btn.Cursor = [System.Windows.Input.Cursors]::Hand
    $btn.Background = New-LiteBrush $script:theme.CardBg
    $btn.BorderBrush = New-LiteBrush $(if ($Highlight) { $script:theme.Accent } else { $script:theme.BorderSubtle })
    $btn.BorderThickness = New-Object System.Windows.Thickness(1)
    $btn.HorizontalContentAlignment = 'Stretch'
    $btn.VerticalContentAlignment = 'Stretch'

    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Margin = New-Object System.Windows.Thickness(14, 12, 14, 12)
    $t = New-Object System.Windows.Controls.TextBlock
    $t.Text = $Title
    $t.FontSize = 14.5
    $t.FontWeight = 'Bold'
    $t.Foreground = New-LiteBrush $(if ($Highlight) { $script:theme.Accent } else { $script:theme.TextPrimary })
    $d = New-Object System.Windows.Controls.TextBlock
    $d.Text = $Description
    $d.FontSize = 11.8
    $d.Foreground = New-LiteBrush $script:theme.TextMuted
    $d.TextWrapping = 'Wrap'
    $d.Margin = New-Object System.Windows.Thickness(0, 6, 0, 0)
    $sp.Children.Add($t) | Out-Null
    $sp.Children.Add($d) | Out-Null
    $btn.Content = $sp

    $tpl = @'
<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="Button">
  <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="10">
    <ContentPresenter/>
  </Border>
  <ControlTemplate.Triggers>
    <Trigger Property="IsMouseOver" Value="True">
      <Setter TargetName="bd" Property="Background" Value="#1E2A35"/>
      <Setter TargetName="bd" Property="BorderBrush" Value="#34D399"/>
    </Trigger>
  </ControlTemplate.Triggers>
</ControlTemplate>
'@
    $btn.Template = [Windows.Markup.XamlReader]::Parse($tpl)
    $btn.Add_Click({
        if (-not $script:isAdmin -and $ModalId -in @('storage', 'services', 'wudrivers', 'mpo', 'restore')) {
            [System.Windows.MessageBox]::Show($window, $script:str.dlg_admin_required, $script:str.app_title, [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Warning) | Out-Null
            return
        }
        Show-LiteModal -ModalId $ModalId -Owner $window -Strings $script:str -Theme $script:theme -ToolkitDir $scriptDir
        Update-LiteStatus
    }.GetNewClosure())
    return $btn
}

function Update-LiteStatus {
    $sum = Get-LiteSystemSummary
    if ($sum.DefenderRT -eq $true) {
        $ValDefender.Text = 'ON'
        $ValDefender.Foreground = New-LiteBrush $script:theme.StatusOk
    } elseif ($sum.DefenderRT -eq $false) {
        $ValDefender.Text = 'OFF'
        $ValDefender.Foreground = New-LiteBrush $script:theme.StatusBad
    } else {
        $ValDefender.Text = 'N/A'
        $ValDefender.Foreground = New-LiteBrush $script:theme.TextMuted
    }
    $ValRam.Text = ("{0} / {1} MB" -f $sum.UsedRamMB, $sum.TotalRamMB)
    $ValDisk.Text = ("{0} GB" -f $sum.DiskFreeGB)
    $ValOS.Text = $sum.OSLabel
}

# Populate tabs
$cardDefs = @{
    Quick = @(
        @{ T = $script:str.card_audit_title;   D = $script:str.card_audit_desc;   Id = 'audit';   H = $true },
        @{ T = $script:str.card_storage_title; D = $script:str.card_storage_desc; Id = 'storage'; H = $true },
        @{ T = $script:str.card_visuals_title; D = $script:str.card_visuals_desc; Id = 'visuals'; H = $false },
        @{ T = $script:str.card_apps_title;    D = $script:str.card_apps_desc;    Id = 'apps';    H = $false }
    )
    Diag = @(
        @{ T = $script:str.card_audit_title;   D = $script:str.card_audit_desc;   Id = 'audit';   H = $false },
        @{ T = $script:str.card_drift_title;   D = $script:str.card_drift_desc;   Id = 'drift';   H = $false },
        @{ T = $script:str.card_storage_title; D = $script:str.card_storage_desc; Id = 'storage'; H = $true }
    )
    Perf = @(
        @{ T = $script:str.card_visuals_title;   D = $script:str.card_visuals_desc;   Id = 'visuals';   H = $false },
        @{ T = $script:str.card_services_title;  D = $script:str.card_services_desc;  Id = 'services';  H = $false },
        @{ T = $script:str.card_wudrivers_title; D = $script:str.card_wudrivers_desc; Id = 'wudrivers'; H = $false },
        @{ T = $script:str.card_mpo_title;       D = $script:str.card_mpo_desc;       Id = 'mpo';       H = $false }
    )
    Apps = @(
        @{ T = $script:str.card_apps_title;     D = $script:str.card_apps_desc;     Id = 'apps';     H = $false },
        @{ T = $script:str.card_branding_title; D = $script:str.card_branding_desc; Id = 'branding'; H = $false },
        @{ T = $script:str.card_restore_title;  D = $script:str.card_restore_desc;  Id = 'restore';  H = $false }
    )
}

foreach ($c in $cardDefs.Quick) { $PanelQuick.Children.Add((New-LiteCard -Title $c.T -Description $c.D -ModalId $c.Id -Highlight $c.H)) | Out-Null }
foreach ($c in $cardDefs.Diag)  { $PanelDiag.Children.Add((New-LiteCard -Title $c.T -Description $c.D -ModalId $c.Id -Highlight $c.H)) | Out-Null }
foreach ($c in $cardDefs.Perf)  { $PanelPerf.Children.Add((New-LiteCard -Title $c.T -Description $c.D -ModalId $c.Id -Highlight $c.H)) | Out-Null }
foreach ($c in $cardDefs.Apps)  { $PanelApps.Children.Add((New-LiteCard -Title $c.T -Description $c.D -ModalId $c.Id -Highlight $c.H)) | Out-Null }

$BtnRefresh.Add_Click({ Update-LiteStatus })
$BtnHelp.Add_Click({
    $doc = Join-Path $scriptDir ("docs\help-{0}.html" -f $activeLang)
    if (Test-Path -LiteralPath $doc) { Start-Process -FilePath $doc }
})
$BtnLang.Add_Click({
    $next = if ($activeLang -eq 'fr') { 'en' } else { 'fr' }
    $guiPath = Join-Path $scriptDir 'GulOS-Lite-GUI.ps1'
    Start-Process -FilePath 'powershell.exe' -ArgumentList @('-STA', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"{0}"' -f $guiPath), '-Lang', $next)
    $window.Close()
})
$BtnElevate.Add_Click({
    $guiPath = Join-Path $scriptDir 'GulOS-Lite-GUI.ps1'
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList @('-STA', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"{0}"' -f $guiPath), '-Lang', $activeLang)
    $window.Close()
})

Update-LiteStatus

if ($SelfTest) {
    $null = $PanelQuick.Children.Count
    Write-Host ("GUI SelfTest OK (lang={0}, cards={1}/{2}/{3}/{4}, admin={5})" -f $activeLang, $PanelQuick.Children.Count, $PanelDiag.Children.Count, $PanelPerf.Children.Count, $PanelApps.Children.Count, $script:isAdmin)
    exit 0
}

if (-not [string]::IsNullOrWhiteSpace($PreviewOut)) {
    $targetWin = $window
    if (-not [string]::IsNullOrWhiteSpace($PreviewModal)) {
        $targetWin = Build-LiteModalWindow -ModalId $PreviewModal -Owner $null -Strings $script:str -Theme $script:theme -ToolkitDir $scriptDir -SkipAutoRun
    }
    $w = [int]$targetWin.Width
    $h = [int]$targetWin.Height
    $root = $targetWin.Content
    $targetWin.Content = $null
    $wrap = New-Object System.Windows.Controls.Border
    $wrap.Background = $targetWin.Background
    $wrap.Child = $root
    $wrap.Measure((New-Object System.Windows.Size($w, $h)))
    $wrap.Arrange((New-Object System.Windows.Rect(0, 0, $w, $h)))
    $wrap.UpdateLayout()
    $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($w, $h, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($wrap)
    $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    $fs = [System.IO.File]::OpenWrite($PreviewOut)
    try { $enc.Save($fs) } finally { $fs.Close() }
    Write-Host ("Preview rendered: {0}" -f $PreviewOut)
    exit 0
}

[void]$window.ShowDialog()
exit 0
