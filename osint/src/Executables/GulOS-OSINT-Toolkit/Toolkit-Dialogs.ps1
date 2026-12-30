# GulOS OSINT Toolkit - Native WPF Modal Dialogs (NoConsole, Async)
# PowerShell 5.1 strict, pure ASCII. Localized strings loaded from parent GUI $script:str.

function Remove-ConsoleNoise {
    param([string]$Line)
    if ([string]::IsNullOrWhiteSpace($Line)) { return $null }
    $clean = ($Line -replace '\x1B\[[0-9;?]*[A-Za-z]', '')
    $clean = ($clean -replace '[\x00-\x08\x0B-\x1F]+', ' ').TrimEnd()
    $trim = $clean.Trim()
    if ([string]::IsNullOrWhiteSpace($trim)) { return $null }
    if ($trim -match '^[\-\/\\\|\s]+$') { return $null }
    if ($trim -match '^\d+(\.\d+)?\s*(B|KB|MB|GB)\s*/\s*\d+') { return $null }
    return $clean
}

function ConvertFrom-JsonArray {
    param([string]$Json)
    if ([string]::IsNullOrWhiteSpace($Json)) { return }
    $parsed = $Json | ConvertFrom-Json
    if ($null -eq $parsed) { return }
    foreach ($item in $parsed) {
        if ($null -ne $item) { $item }
    }
}

function New-ModalStyleButton {
    param(
        [string]$Text,
        [hashtable]$Theme,
        [string]$Kind = 'Normal'
    )
    $bg = $Theme.BtnSlate
    $fg = $Theme.TextPrimary
    $bd = $Theme.BorderSubtle
    $fw = 'Normal'
    if ($Kind -eq 'Primary') {
        $bg = $Theme.Accent
        $fg = $Theme.BgNight
        $bd = $Theme.Accent
        $fw = 'Bold'
    } elseif ($Kind -eq 'Danger') {
        $bg = '#451A1E'
        $fg = '#FCA5A5'
        $bd = $Theme.StatusBad
        $fw = 'SemiBold'
    } elseif ($Kind -eq 'Warn') {
        $bg = '#3F2B0D'
        $fg = '#FDE68A'
        $bd = $Theme.StatusWarn
        $fw = 'SemiBold'
    }
    $btn = New-Object System.Windows.Controls.Button
    $btn.Content = $Text
    $btn.Background = New-Brush $bg
    $btn.Foreground = New-Brush $fg
    $btn.BorderBrush = New-Brush $bd
    $btn.BorderThickness = New-Object System.Windows.Thickness(1)
    $btn.Padding = New-Object System.Windows.Thickness(13, 7, 13, 7)
    $btn.Margin = New-Object System.Windows.Thickness(0, 0, 8, 8)
    $btn.FontSize = 12
    $btn.FontWeight = $fw
    $btn.Cursor = [System.Windows.Input.Cursors]::Hand

    $tpl = @'
<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="Button">
  <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
          BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="6" Padding="{TemplateBinding Padding}">
    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
  </Border>
  <ControlTemplate.Triggers>
    <Trigger Property="IsMouseOver" Value="True">
      <Setter TargetName="bd" Property="Opacity" Value="0.88"/>
    </Trigger>
    <Trigger Property="IsEnabled" Value="False">
      <Setter TargetName="bd" Property="Opacity" Value="0.45"/>
    </Trigger>
  </ControlTemplate.Triggers>
</ControlTemplate>
'@
    $btn.Template = [Windows.Markup.XamlReader]::Parse($tpl)
    return $btn
}

function New-ModalInputBox {
    param([hashtable]$Theme, [string]$Text = '', [int]$Width = 220)
    $tb = New-Object System.Windows.Controls.TextBox
    $tb.Text = $Text
    $tb.Width = $Width
    $tb.Background = New-Brush '#081520'
    $tb.Foreground = New-Brush $Theme.TextPrimary
    $tb.CaretBrush = New-Brush $Theme.Accent
    $tb.BorderBrush = New-Brush $Theme.BorderSubtle
    $tb.BorderThickness = New-Object System.Windows.Thickness(1)
    $tb.Padding = New-Object System.Windows.Thickness(8, 5, 8, 5)
    $tb.FontSize = 12
    $tb.VerticalContentAlignment = 'Center'
    return $tb
}

function New-ModalCombo {
    param([hashtable]$Theme, [int]$Width = 220)
    $cb = New-Object System.Windows.Controls.ComboBox
    $cb.Width = $Width
    $cb.FontSize = 12
    $cb.Foreground = New-Brush $Theme.TextPrimary
    $cb.Background = New-Brush '#081520'
    $cb.BorderBrush = New-Brush $Theme.BorderSubtle
    $cb.Cursor = [System.Windows.Input.Cursors]::Hand

    $tpl = @'
<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
                 xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
                 TargetType="ComboBox">
  <Grid>
    <ToggleButton x:Name="ToggleButton" Focusable="False" ClickMode="Press"
                  IsChecked="{Binding Path=IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
      <ToggleButton.Template>
        <ControlTemplate TargetType="ToggleButton">
          <Border x:Name="tbBd" Background="#081520" BorderBrush="__BORDER__" BorderThickness="1" CornerRadius="6" Padding="10,6">
            <Grid>
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="18"/>
              </Grid.ColumnDefinitions>
              <Path Grid.Column="1" Data="M 0 0 L 4.5 4.5 L 9 0 Z" Fill="__ACCENT2__"
                    HorizontalAlignment="Right" VerticalAlignment="Center"/>
            </Grid>
          </Border>
          <ControlTemplate.Triggers>
            <Trigger Property="IsMouseOver" Value="True">
              <Setter TargetName="tbBd" Property="BorderBrush" Value="__ACCENT2__"/>
            </Trigger>
          </ControlTemplate.Triggers>
        </ControlTemplate>
      </ToggleButton.Template>
    </ToggleButton>
    <ContentPresenter x:Name="ContentSite" IsHitTestVisible="False"
                      Content="{TemplateBinding SelectionBoxItem}"
                      ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                      ContentTemplateSelector="{TemplateBinding ItemTemplateSelector}"
                      Margin="10,6,26,6" VerticalAlignment="Center" HorizontalAlignment="Left"
                      TextElement.Foreground="__TEXT__"/>
    <Popup x:Name="Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}"
           AllowsTransparency="True" Focusable="False" PopupAnimation="Slide">
      <Border MinWidth="{TemplateBinding ActualWidth}" MaxHeight="220" Margin="0,3,0,0"
              Background="__PANEL__" BorderBrush="__BORDER__" BorderThickness="1" CornerRadius="6" Padding="3">
        <ScrollViewer SnapsToDevicePixels="True">
          <StackPanel IsItemsHost="True" KeyboardNavigation.DirectionalNavigation="Contained"/>
        </ScrollViewer>
      </Border>
    </Popup>
  </Grid>
</ControlTemplate>
'@
    $tpl = $tpl.
        Replace('__BORDER__', $Theme.BorderSubtle).
        Replace('__ACCENT2__', $Theme.AccentSecondary).
        Replace('__TEXT__', $Theme.TextPrimary).
        Replace('__PANEL__', $Theme.PanelDark)
    $cb.Template = [Windows.Markup.XamlReader]::Parse($tpl)

    $itemStyleXaml = @'
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
       xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
       TargetType="ComboBoxItem">
  <Setter Property="Foreground" Value="__TEXT__"/>
  <Setter Property="Background" Value="Transparent"/>
  <Setter Property="Padding" Value="9,6"/>
  <Setter Property="FontSize" Value="12"/>
  <Setter Property="Cursor" Value="Hand"/>
  <Setter Property="Template">
    <Setter.Value>
      <ControlTemplate TargetType="ComboBoxItem">
        <Border x:Name="ibd" Background="{TemplateBinding Background}" CornerRadius="4" Padding="{TemplateBinding Padding}">
          <ContentPresenter/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsHighlighted" Value="True">
            <Setter TargetName="ibd" Property="Background" Value="__SLATE__"/>
          </Trigger>
          <Trigger Property="IsSelected" Value="True">
            <Setter TargetName="ibd" Property="Background" Value="__HOVER__"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
          </Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate>
    </Setter.Value>
  </Setter>
</Style>
'@
    $itemStyleXaml = $itemStyleXaml.
        Replace('__TEXT__', $Theme.TextPrimary).
        Replace('__SLATE__', $Theme.BtnSlate).
        Replace('__HOVER__', $Theme.CardHover)
    $cb.ItemContainerStyle = [Windows.Markup.XamlReader]::Parse($itemStyleXaml)
    return $cb
}

function New-ModalPasswordBox {
    param([hashtable]$Theme, [int]$Width = 190)
    $pb = New-Object System.Windows.Controls.PasswordBox
    $pb.Width = $Width
    $pb.Background = New-Brush '#081520'
    $pb.Foreground = New-Brush $Theme.TextPrimary
    $pb.CaretBrush = New-Brush $Theme.Accent
    $pb.BorderBrush = New-Brush $Theme.BorderSubtle
    $pb.BorderThickness = New-Object System.Windows.Thickness(1)
    $pb.Padding = New-Object System.Windows.Thickness(8, 5, 8, 5)
    $pb.FontSize = 12
    $pb.VerticalContentAlignment = 'Center'
    return $pb
}

function Confirm-ModalAction {
    param([System.Windows.Window]$Owner, [pscustomobject]$Strings, [string]$Message)
    $res = [System.Windows.MessageBox]::Show($Owner, $Message, $Strings.dlg_confirm_title, [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
    return ($res -eq [System.Windows.MessageBoxResult]::Yes)
}

function New-ModalLabel {
    param([string]$Text, [hashtable]$Theme, [bool]$Muted = $true)
    $l = New-Object System.Windows.Controls.TextBlock
    $l.Text = $Text
    $l.FontSize = 11.8
    $l.Foreground = New-Brush $(if ($Muted) { $Theme.TextMuted } else { $Theme.TextPrimary })
    $l.VerticalAlignment = 'Center'
    $l.Margin = New-Object System.Windows.Thickness(0, 0, 8, 0)
    return $l
}

function Invoke-SilentScriptSync {
    param([string]$ScriptPath, [string]$Arguments = '')
    if (-not (Test-Path -LiteralPath $ScriptPath)) { return '' }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'powershell.exe'
    $psi.Arguments = ('-NoProfile -ExecutionPolicy Bypass -File "{0}" {1}' -f $ScriptPath, $Arguments)
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $p = New-Object System.Diagnostics.Process
    $p.StartInfo = $psi
    [void]$p.Start()
    $out = $p.StandardOutput.ReadToEnd()
    $null = $p.StandardError.ReadToEnd()
    [void]$p.WaitForExit(15000)
    return $out.Trim()
}

function New-ThemedModal {
    param(
        [System.Windows.Window]$Owner,
        [hashtable]$Theme,
        [pscustomobject]$Strings,
        [string]$Title,
        [string]$Subtitle,
        [string]$WarningText = '',
        [int]$Width = 780,
        [int]$Height = 560
    )
    $xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStartupLocation="CenterOwner"
        ResizeMode="CanResize"
        MinWidth="640" MinHeight="460"
        UseLayoutRounding="True"
        SnapsToDevicePixels="True"
        TextOptions.TextFormattingMode="Display"
        FontFamily="Segoe UI"
        Background="__BG__">
  <Border x:Name="ModalRoot" Background="__BG__">
    <Grid>
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="2"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="52"/>
      </Grid.RowDefinitions>

      <Border Grid.Row="0" Background="__PANEL__" Padding="22,15">
        <StackPanel>
          <TextBlock x:Name="DlgTitle" FontSize="17" FontWeight="Bold" Foreground="__TEXT__" TextWrapping="Wrap"/>
          <TextBlock x:Name="DlgSub" FontSize="12" Foreground="__MUTED__" Margin="0,3,0,0" TextWrapping="Wrap"/>
        </StackPanel>
      </Border>
      <Border Grid.Row="1" Background="__ACCENT__"/>

      <Border x:Name="DlgWarnBox" Grid.Row="2" Margin="20,14,20,0" Padding="12,8" CornerRadius="7"
              Background="#2D210B" BorderBrush="__WARN__" BorderThickness="1" Visibility="Collapsed">
        <TextBlock x:Name="DlgWarnText" FontSize="11.8" Foreground="#FDE68A" TextWrapping="Wrap"/>
      </Border>

      <Border Grid.Row="3" Margin="20,14,20,0" Padding="14,12,14,6" CornerRadius="9"
              Background="__CARD__" BorderBrush="__BORDER__" BorderThickness="1">
        <StackPanel x:Name="DlgControls"/>
      </Border>

      <Grid Grid.Row="4" Margin="20,12,20,4">
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="Auto"/>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <TextBlock x:Name="DlgLogLabel" Grid.Column="0" FontSize="10" FontWeight="Bold" Foreground="__MUTED__" VerticalAlignment="Center"/>
        <ProgressBar x:Name="DlgProgress" Grid.Column="1" Height="6" Margin="14,0,14,0" IsIndeterminate="True" Visibility="Collapsed"
                     Foreground="__ACCENT__" Background="__PANEL__" BorderThickness="0" VerticalAlignment="Center"/>
        <TextBlock x:Name="DlgStatus" Grid.Column="2" FontSize="11.2" FontWeight="SemiBold" Foreground="__MUTED__" VerticalAlignment="Center"/>
      </Grid>

      <Border Grid.Row="5" Margin="20,4,20,14" CornerRadius="8" Background="#050C12" BorderBrush="__BORDER__" BorderThickness="1">
        <TextBox x:Name="DlgLog" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"
                 HorizontalScrollBarVisibility="Auto" Background="Transparent" BorderThickness="0"
                 Foreground="#E2F4FA" FontFamily="Consolas" FontSize="11.8" Padding="12,10"/>
      </Border>

      <Border Grid.Row="6" Background="__PANEL__" BorderBrush="__BORDER__" BorderThickness="0,1,0,0" Padding="20,0">
        <Grid VerticalAlignment="Center">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <StackPanel x:Name="DlgFooterLeft" Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center"/>
          <StackPanel x:Name="DlgFooterRight" Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center"/>
        </Grid>
      </Border>
    </Grid>
  </Border>
</Window>
'@
    $resolved = $xaml.
        Replace('__BG__', $Theme.BgNight).
        Replace('__PANEL__', $Theme.PanelDark).
        Replace('__CARD__', $Theme.CardBg).
        Replace('__BORDER__', $Theme.BorderSubtle).
        Replace('__ACCENT__', $Theme.Accent).
        Replace('__WARN__', $Theme.StatusWarn).
        Replace('__TEXT__', $Theme.TextPrimary).
        Replace('__MUTED__', $Theme.TextMuted)

    $sr = New-Object System.IO.StringReader($resolved)
    $xr = [System.Xml.XmlReader]::Create($sr)
    try { $win = [Windows.Markup.XamlReader]::Load($xr) } finally { $xr.Close(); $sr.Close() }

    $win.Width = $Width
    $win.Height = $Height
    $win.Title = $Title
    if ($null -ne $Owner) { $win.Owner = $Owner }

    $root = $win.FindName('ModalRoot')
    $win.FindName('DlgTitle').Text = $Title
    $win.FindName('DlgSub').Text = $Subtitle
    $win.FindName('DlgLogLabel').Text = $Strings.dlg_log_label
    $statusLbl = $win.FindName('DlgStatus')
    $statusLbl.Text = $Strings.dlg_status_ready
    $progress = $win.FindName('DlgProgress')
    $logBox = $win.FindName('DlgLog')
    $controls = $win.FindName('DlgControls')
    $warnBox = $win.FindName('DlgWarnBox')
    $warnText = $win.FindName('DlgWarnText')
    $footerLeft = $win.FindName('DlgFooterLeft')
    $footerRight = $win.FindName('DlgFooterRight')

    if (-not [string]::IsNullOrWhiteSpace($WarningText)) {
        $warnText.Text = $WarningText
        $warnBox.Visibility = 'Visible'
    }

    $btnCopy = New-ModalStyleButton -Text $Strings.dlg_btn_copy -Theme $Theme -Kind 'Normal'
    $btnCopy.Margin = New-Object System.Windows.Thickness(0, 0, 8, 0)
    $btnCopy.Add_Click({
        try {
            if (-not [string]::IsNullOrEmpty($logBox.Text)) {
                [System.Windows.Clipboard]::SetText($logBox.Text)
                $statusLbl.Text = $Strings.dlg_status_copied
            }
        } catch { }
    }.GetNewClosure())
    [void]$footerLeft.Children.Add($btnCopy)

    $btnClose = New-ModalStyleButton -Text $Strings.dlg_btn_close -Theme $Theme -Kind 'Normal'
    $btnClose.Margin = New-Object System.Windows.Thickness(0)
    $btnClose.Add_Click({ $win.Close() }.GetNewClosure())
    [void]$footerRight.Children.Add($btnClose)

    $state = [hashtable]::Synchronized(@{
        Running = $false
        ActionButtons = New-Object System.Collections.Generic.List[object]
        Timer = $null
        Proc = $null
        Mutated = $false
    })

    $win.Add_Closing({
        if ($null -ne $state.Timer) { try { $state.Timer.Stop() } catch { } }
        if ($null -ne $state.Proc -and -not $state.Proc.HasExited) {
            try { $state.Proc.Kill() } catch { }
        }
    }.GetNewClosure())

    return @{
        Window = $win
        Root = $root
        Controls = $controls
        Log = $logBox
        Status = $statusLbl
        Progress = $progress
        State = $state
        WarnBox = $warnBox
        WarnText = $warnText
        Strings = $Strings
        Theme = $Theme
    }
}

function Invoke-ModalScript {
    param(
        [hashtable]$Modal,
        [string]$ScriptPath,
        [string]$Arguments = '',
        [switch]$AppendLog,
        [switch]$MarksMutated,
        [hashtable]$EnvVars = $null,
        [scriptblock]$OnComplete = $null
    )
    if ($Modal.State.Running) { return }
    if (-not (Test-Path -LiteralPath $ScriptPath)) {
        $Modal.Log.Text = ("Script not found: {0}" -f $ScriptPath)
        return
    }
    if (-not $AppendLog) { $Modal.Log.Clear() }
    $Modal.State.Running = $true
    if ($MarksMutated) { $Modal.State.Mutated = $true }
    $Modal.Progress.Visibility = 'Visible'
    $Modal.Status.Text = $Modal.Strings.dlg_status_running
    $Modal.Status.Foreground = New-Brush $Modal.Theme.AccentSecondary
    foreach ($b in $Modal.State.ActionButtons) { $b.IsEnabled = $false }

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'powershell.exe'
    $psi.Arguments = ('-NoProfile -ExecutionPolicy Bypass -File "{0}" {1}' -f $ScriptPath, $Arguments)
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    if ($null -ne $EnvVars) {
        foreach ($ek in $EnvVars.Keys) {
            $psi.EnvironmentVariables[[string]$ek] = [string]$EnvVars[$ek]
        }
    }

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    $Modal.State.Proc = $proc
    try {
        [void]$proc.Start()
    } catch {
        $Modal.Log.AppendText($_.Exception.Message + "`r`n")
        $Modal.Progress.Visibility = 'Collapsed'
        $Modal.Status.Text = $Modal.Strings.dlg_status_error
        $Modal.Status.Foreground = New-Brush $Modal.Theme.StatusWarn
        $Modal.State.Running = $false
        foreach ($b in $Modal.State.ActionButtons) { $b.IsEnabled = $true }
        return
    }

    $ctx = @{
        OutTask = $proc.StandardOutput.ReadLineAsync()
        ErrTask = $proc.StandardError.ReadLineAsync()
        OutDone = $false
        ErrDone = $false
    }

    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(75)
    $Modal.State.Timer = $timer
    $timer.Add_Tick({
        $drained = 0
        while (-not $ctx.OutDone -and $ctx.OutTask.IsCompleted -and $drained -lt 40) {
            $drained++
            $line = $ctx.OutTask.Result
            if ($null -eq $line) { $ctx.OutDone = $true }
            else {
                $clean = Remove-ConsoleNoise -Line $line
                if ($null -ne $clean) {
                    $Modal.Log.AppendText($clean + "`r`n")
                    $Modal.Log.ScrollToEnd()
                }
                $ctx.OutTask = $proc.StandardOutput.ReadLineAsync()
            }
        }
        $drainedE = 0
        while (-not $ctx.ErrDone -and $ctx.ErrTask.IsCompleted -and $drainedE -lt 20) {
            $drainedE++
            $eline = $ctx.ErrTask.Result
            if ($null -eq $eline) { $ctx.ErrDone = $true }
            else {
                $cleanE = Remove-ConsoleNoise -Line $eline
                if ($null -ne $cleanE) {
                    $Modal.Log.AppendText($cleanE + "`r`n")
                    $Modal.Log.ScrollToEnd()
                }
                $ctx.ErrTask = $proc.StandardError.ReadLineAsync()
            }
        }
        if ($proc.HasExited -and $ctx.OutDone -and $ctx.ErrDone) {
            $timer.Stop()
            $exitCode = $proc.ExitCode
            $Modal.Progress.Visibility = 'Collapsed'
            if ($exitCode -eq 0) {
                $Modal.Status.Text = $Modal.Strings.dlg_status_done
                $Modal.Status.Foreground = New-Brush $Modal.Theme.StatusOk
            } else {
                $Modal.Status.Text = ("{0} (code {1})" -f $Modal.Strings.dlg_status_error, $exitCode)
                $Modal.Status.Foreground = New-Brush $Modal.Theme.StatusWarn
            }
            $Modal.State.Running = $false
            $Modal.State.Proc = $null
            foreach ($b in $Modal.State.ActionButtons) { $b.IsEnabled = $true }
            if ($null -ne $OnComplete) { & $OnComplete $exitCode }
        }
    }.GetNewClosure())
    $timer.Start()
}

function Show-ModalWindow {
    param([hashtable]$Modal, [string]$PreviewPath = '')
    if (-not [string]::IsNullOrWhiteSpace($PreviewPath)) {
        $Modal.Window.Owner = $null
        $Modal.Window.WindowStartupLocation = 'Manual'
        $Modal.Window.Left = -20000
        $Modal.Window.Top = -20000
        $Modal.Window.ShowInTaskbar = $false
        $Modal.Window.Show()
        $Modal.Window.UpdateLayout()
        $w = [int][Math]::Ceiling($Modal.Root.ActualWidth)
        $h = [int][Math]::Ceiling($Modal.Root.ActualHeight)
        if ($w -le 0) { $w = [int]$Modal.Window.Width }
        if ($h -le 0) { $h = [int]$Modal.Window.Height }
        $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($w, $h, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
        $rtb.Render($Modal.Root)
        $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
        $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
        $parent = Split-Path -Path $PreviewPath -Parent
        if (-not [string]::IsNullOrWhiteSpace($parent) -and -not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
        $fs = [System.IO.File]::Open($PreviewPath, [System.IO.FileMode]::Create)
        try { $enc.Save($fs) } finally { $fs.Close() }
        $Modal.Window.Close()
        Write-Output ("MODAL_SCREENSHOT_SAVED={0} ({1}x{2})" -f $PreviewPath, $w, $h)
        return $false
    }
    [void]$Modal.Window.ShowDialog()
    return [bool]$Modal.State.Mutated
}

function Show-OsintAuditDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [ValidateSet('Offline', 'Online', 'Drift')][string]$Mode = 'Offline', [string]$PreviewPath = '')
    $title = if ($Mode -eq 'Online') { $Strings.btn_audit_online } elseif ($Mode -eq 'Drift') { $Strings.btn_drift } else { $Strings.btn_audit }
    $sub = if ($Mode -eq 'Online') { $Strings.desc_audit_online } elseif ($Mode -eq 'Drift') { $Strings.desc_drift } else { $Strings.desc_audit }
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $title -Subtitle $sub

    $row = New-Object System.Windows.Controls.WrapPanel
    $btnRun = New-ModalStyleButton -Text $Strings.dlg_btn_run -Theme $Theme -Kind 'Primary'
    [void]$row.Children.Add($btnRun)
    [void]$m.State.ActionButtons.Add($btnRun)

    if ($Mode -eq 'Drift') {
        $scriptPath = Join-Path $ToolkitDir 'Check-Drift.ps1'
        $btnRun.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-CheckOnly -NoPrompt' }.GetNewClosure())
        $btnReapply = New-ModalStyleButton -Text $Strings.dlg_btn_reapply -Theme $Theme -Kind 'Warn'
        $btnReapply.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Reapply -NoPrompt' -MarksMutated }.GetNewClosure())
        [void]$row.Children.Add($btnReapply)
        [void]$m.State.ActionButtons.Add($btnReapply)
        [void]$m.Controls.Children.Add($row)
        if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
            $m.Window.Add_ContentRendered({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-CheckOnly -NoPrompt' }.GetNewClosure())
        }
    } else {
        $scriptPath = Join-Path $ToolkitDir 'Check-OpsecLeaks.ps1'
        $argsStr = if ($Mode -eq 'Online') { '-OnlineCheck -NoPrompt' } else { '-NoPrompt' }
        $btnRun.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments $argsStr }.GetNewClosure())
        $btnExp = New-ModalStyleButton -Text $Strings.dlg_act_export_json -Theme $Theme -Kind 'Normal'
        $btnExp.Add_Click({
            $sfd = New-Object Microsoft.Win32.SaveFileDialog
            $sfd.Filter = 'JSON (*.json)|*.json'
            $sfd.FileName = 'opsec-audit.json'
            if ($sfd.ShowDialog() -eq $true) {
                $expArgs = ('{0} -OutputPath "{1}"' -f $argsStr, $sfd.FileName)
                Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments $expArgs
            }
        }.GetNewClosure())
        [void]$row.Children.Add($btnExp)
        [void]$m.State.ActionButtons.Add($btnExp)
        $btnCmp = New-ModalStyleButton -Text $Strings.dlg_act_compare_before -Theme $Theme -Kind 'Normal'
        $btnCmp.Add_Click({
            $before = 'C:\ProgramData\GulOS-OSINT\Logs\before.json'
            if (Test-Path -LiteralPath $before) {
                Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-CompareWith "{0}" -NoPrompt' -f $before)
            } else {
                $m.Log.Text = $Strings.dlg_msg_no_before
            }
        }.GetNewClosure())
        [void]$row.Children.Add($btnCmp)
        [void]$m.State.ActionButtons.Add($btnCmp)
        [void]$m.Controls.Children.Add($row)
        if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
            $m.Window.Add_ContentRendered({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments $argsStr }.GetNewClosure())
        }
    }
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintKillSwitchDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Toggle-KillSwitch.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_killswitch -Subtitle $Strings.desc_killswitch -WarningText $Strings.dlg_warn_vpn

    $r1 = New-Object System.Windows.Controls.WrapPanel
    $r1.Margin = New-Object System.Windows.Thickness(0, 0, 0, 6)
    [void]$r1.Children.Add((New-ModalLabel -Text $Strings.dlg_lbl_adapter -Theme $Theme))
    $cmbAd = New-ModalCombo -Theme $Theme -Width 210
    [void]$r1.Children.Add($cmbAd)
    $epLbl = New-ModalLabel -Text $Strings.dlg_lbl_endpoint -Theme $Theme
    $epLbl.Margin = New-Object System.Windows.Thickness(14, 0, 8, 0)
    [void]$r1.Children.Add($epLbl)
    $txtEp = New-ModalInputBox -Theme $Theme -Width 165
    [void]$r1.Children.Add($txtEp)
    [void]$m.Controls.Children.Add($r1)

    $r2 = New-Object System.Windows.Controls.WrapPanel
    $bLan = New-ModalStyleButton -Text $Strings.dlg_act_ks_lan -Theme $Theme -Kind 'Primary'
    $bStrict = New-ModalStyleButton -Text $Strings.dlg_act_ks_strict -Theme $Theme -Kind 'Warn'
    $bOff = New-ModalStyleButton -Text $Strings.dlg_act_ks_off -Theme $Theme -Kind 'Danger'
    foreach ($b in @($bLan, $bStrict, $bOff)) {
        [void]$r2.Children.Add($b)
        [void]$m.State.ActionButtons.Add($b)
    }
    [void]$m.Controls.Children.Add($r2)

    if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
        $json = Invoke-SilentScriptSync -ScriptPath $scriptPath -Arguments '-Action Status -NoPrompt'
        try {
            $st = $json | ConvertFrom-Json
            foreach ($adName in @($st.Adapters)) { [void]$cmbAd.Items.Add([string]$adName) }
            if ($cmbAd.Items.Count -gt 0) { $cmbAd.SelectedIndex = 0 }
            $m.Log.Text = ("Kill-Switch active: {0}  |  Rules: {1}`r`n" -f $st.Active, $st.RuleCount)
        } catch { }
    } else {
        [void]$cmbAd.Items.Add('WireGuard-Tunnel')
        $cmbAd.SelectedIndex = 0
        $m.Log.Text = "Kill-Switch active: False  |  Rules: 0`r`n"
    }

    $bLan.Add_Click({
        $ad = [string]$cmbAd.SelectedItem
        $ep = $txtEp.Text.Trim()
        $a = ('-Action EnableLan -AdapterName "{0}" -EndpointIp "{1}" -NoPrompt' -f $ad, $ep)
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments $a -MarksMutated
    }.GetNewClosure())
    $bStrict.Add_Click({
        if (-not (Confirm-ModalAction -Owner $m.Window -Strings $Strings -Message $Strings.dlg_confirm_ks_strict)) { return }
        $ad = [string]$cmbAd.SelectedItem
        $ep = $txtEp.Text.Trim()
        $a = ('-Action EnableStrict -AdapterName "{0}" -EndpointIp "{1}" -NoPrompt' -f $ad, $ep)
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments $a -MarksMutated
    }.GetNewClosure())
    $bOff.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Disable -NoPrompt' -MarksMutated }.GetNewClosure())

    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintMacDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Toggle-MacSpoof.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_mac -Subtitle $Strings.desc_mac -WarningText $Strings.dlg_warn_admin

    $r1 = New-Object System.Windows.Controls.WrapPanel
    $r1.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
    [void]$r1.Children.Add((New-ModalLabel -Text $Strings.dlg_lbl_adapter -Theme $Theme))
    $cmbAd = New-ModalCombo -Theme $Theme -Width 200
    [void]$r1.Children.Add($cmbAd)
    $vLbl = New-ModalLabel -Text $Strings.dlg_lbl_vendor -Theme $Theme
    $vLbl.Margin = New-Object System.Windows.Thickness(14, 0, 8, 0)
    [void]$r1.Children.Add($vLbl)
    $cmbVendor = New-ModalCombo -Theme $Theme -Width 160
    foreach ($v in @('a - Intel (00:1B:21)', 'b - Realtek (00:E0:4C)', 'c - Dell (14:FE:B5)', 'd - Lenovo (28:D2:44)')) { [void]$cmbVendor.Items.Add($v) }
    $cmbVendor.SelectedIndex = 0
    [void]$r1.Children.Add($cmbVendor)
    [void]$m.Controls.Children.Add($r1)

    $r2 = New-Object System.Windows.Controls.WrapPanel
    $r2.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
    [void]$r2.Children.Add((New-ModalLabel -Text $Strings.dlg_lbl_custom_mac -Theme $Theme))
    $txtMac = New-ModalInputBox -Theme $Theme -Width 200
    [void]$r2.Children.Add($txtMac)
    [void]$m.Controls.Children.Add($r2)

    $r3 = New-Object System.Windows.Controls.WrapPanel
    $bRand = New-ModalStyleButton -Text $Strings.dlg_act_mac_rand -Theme $Theme -Kind 'Primary'
    $bVend = New-ModalStyleButton -Text $Strings.dlg_act_mac_vendor -Theme $Theme -Kind 'Normal'
    $bCust = New-ModalStyleButton -Text $Strings.dlg_act_mac_custom -Theme $Theme -Kind 'Normal'
    $bRest = New-ModalStyleButton -Text $Strings.dlg_act_mac_restore -Theme $Theme -Kind 'Warn'
    foreach ($b in @($bRand, $bVend, $bCust, $bRest)) { [void]$r3.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($r3)

    if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
        $json = Invoke-SilentScriptSync -ScriptPath $scriptPath -Arguments '-Action ListAdapters -NoPrompt'
        try {
            $rows = @(ConvertFrom-JsonArray -Json $json)
            foreach ($r in $rows) {
                [void]$cmbAd.Items.Add([string]$r.Name)
                $m.Log.AppendText(("{0,-14} Status={1,-6} Current={2}  Origin={3}`r`n" -f $r.Name, $r.Status, $r.Current, $r.Origin))
            }
            if ($cmbAd.Items.Count -gt 0) { $cmbAd.SelectedIndex = 0 }
        } catch { }
    }

    $bRand.Add_Click({
        $ad = [string]$cmbAd.SelectedItem
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Random -AdapterName "{0}" -NoPrompt' -f $ad) -MarksMutated
    }.GetNewClosure())
    $bVend.Add_Click({
        $ad = [string]$cmbAd.SelectedItem
        $vc = ([string]$cmbVendor.SelectedItem).Substring(0, 1)
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Vendor -AdapterName "{0}" -VendorCode {1} -NoPrompt' -f $ad, $vc) -MarksMutated
    }.GetNewClosure())
    $bCust.Add_Click({
        $ad = [string]$cmbAd.SelectedItem
        $mc = $txtMac.Text.Trim()
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Custom -AdapterName "{0}" -CustomMac "{1}" -NoPrompt' -f $ad, $mc) -MarksMutated
    }.GetNewClosure())
    $bRest.Add_Click({
        $ad = [string]$cmbAd.SelectedItem
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Restore -AdapterName "{0}" -NoPrompt' -f $ad) -MarksMutated
    }.GetNewClosure())

    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintNetHardenDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Toggle-NetworkHardening.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_netharden -Subtitle $Strings.desc_netharden -Width 820 -Height 580

    $wp = New-Object System.Windows.Controls.WrapPanel
    $specs = @(
        @{ Text = $Strings.dlg_act_pub_on;  Act = 'PublicOn';   Kind = 'Primary'; Confirm = '' },
        @{ Text = $Strings.dlg_act_pub_off; Act = 'PublicOff';  Kind = 'Normal';  Confirm = '' },
        @{ Text = $Strings.dlg_act_v6_off;  Act = 'Ipv6Off';    Kind = 'Warn';    Confirm = $Strings.dlg_confirm_ipv6_off },
        @{ Text = $Strings.dlg_act_v6_on;   Act = 'Ipv6On';     Kind = 'Normal';  Confirm = '' },
        @{ Text = $Strings.dlg_act_nb_off;  Act = 'NetBiosOff'; Kind = 'Normal';  Confirm = '' },
        @{ Text = $Strings.dlg_act_mdns_off;Act = 'MdnsOff';    Kind = 'Normal';  Confirm = '' },
        @{ Text = $Strings.dlg_act_flush;   Act = 'FlushDns';   Kind = 'Normal';  Confirm = '' }
    )
    foreach ($sp in $specs) {
        $b = New-ModalStyleButton -Text $sp.Text -Theme $Theme -Kind $sp.Kind
        $actName = $sp.Act
        $confMsg = $sp.Confirm
        $b.Add_Click({
            if (-not [string]::IsNullOrWhiteSpace($confMsg)) {
                if (-not (Confirm-ModalAction -Owner $m.Window -Strings $Strings -Message $confMsg)) { return }
            }
            Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action {0} -NoPrompt' -f $actName) -AppendLog -MarksMutated
        }.GetNewClosure())
        [void]$wp.Children.Add($b)
        [void]$m.State.ActionButtons.Add($b)
    }
    [void]$m.Controls.Children.Add($wp)

    $wpDoh = New-Object System.Windows.Controls.WrapPanel
    $wpDoh.Margin = New-Object System.Windows.Thickness(0, 2, 0, 0)
    foreach ($dsp in @(
        @{ Text = $Strings.dlg_act_doh_mullvad; Act = 'DohMullvad';    Kind = 'Primary' },
        @{ Text = $Strings.dlg_act_doh_quad9;   Act = 'DohQuad9';      Kind = 'Normal' },
        @{ Text = $Strings.dlg_act_doh_cf;      Act = 'DohCloudflare'; Kind = 'Normal' },
        @{ Text = $Strings.dlg_act_doh_reset;   Act = 'DohReset';      Kind = 'Warn' }
    )) {
        $bd = New-ModalStyleButton -Text $dsp.Text -Theme $Theme -Kind $dsp.Kind
        $dAct = $dsp.Act
        $bd.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action {0} -NoPrompt' -f $dAct) -AppendLog -MarksMutated }.GetNewClosure())
        [void]$wpDoh.Children.Add($bd)
        [void]$m.State.ActionButtons.Add($bd)
    }
    [void]$m.Controls.Children.Add($wpDoh)

    if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
        $m.Window.Add_ContentRendered({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Status -NoPrompt' }.GetNewClosure())
    } else {
        $m.Log.Text = "Profiles : Ethernet=Public`r`nIPv6     : Ethernet=OFF`r`nDNS IPv4 : Ethernet=[1.1.1.1, 1.0.0.1]`r`nmDNS     : OFF`r`n"
    }
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintTimezoneDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Toggle-TimezoneLocale.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_tz -Subtitle $Strings.desc_tz
    $wp = New-Object System.Windows.Controls.WrapPanel
    $bUtc = New-ModalStyleButton -Text $Strings.dlg_act_tz_utc -Theme $Theme -Kind 'Primary'
    $bRes = New-ModalStyleButton -Text $Strings.dlg_act_tz_restore -Theme $Theme -Kind 'Normal'
    $bUtc.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action UTC -NoPrompt' -MarksMutated }.GetNewClosure())
    $bRes.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Restore -NoPrompt' -MarksMutated }.GetNewClosure())
    foreach ($b in @($bUtc, $bRes)) { [void]$wp.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($wp)
    if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
        $m.Window.Add_ContentRendered({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Status -NoPrompt' }.GetNewClosure())
    }
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintCaseDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Manage-CaseWorkspace.ps1'
    $casesRoot = 'C:\OSINT-Cases'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_case -Subtitle $Strings.desc_case -Width 840 -Height 630

    $r1 = New-Object System.Windows.Controls.WrapPanel
    $r1.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
    [void]$r1.Children.Add((New-ModalLabel -Text $Strings.dlg_lbl_case_existing -Theme $Theme))
    $cmbCases = New-ModalCombo -Theme $Theme -Width 230
    [void]$r1.Children.Add($cmbCases)
    $nl = New-ModalLabel -Text $Strings.dlg_lbl_case_new -Theme $Theme
    $nl.Margin = New-Object System.Windows.Thickness(14, 0, 8, 0)
    [void]$r1.Children.Add($nl)
    $txtNew = New-ModalInputBox -Theme $Theme -Width 185
    [void]$r1.Children.Add($txtNew)
    [void]$m.Controls.Children.Add($r1)

    $loadCases = {
        $cmbCases.Items.Clear()
        $json = Invoke-SilentScriptSync -ScriptPath $scriptPath -Arguments '-Action List -NoPrompt'
        try {
            $list = $json | ConvertFrom-Json
            foreach ($nm in @($list)) {
                if (-not [string]::IsNullOrWhiteSpace([string]$nm)) { [void]$cmbCases.Items.Add([string]$nm) }
            }
            if ($cmbCases.Items.Count -gt 0) { $cmbCases.SelectedIndex = 0 }
        } catch { }
    }
    if ([string]::IsNullOrWhiteSpace($PreviewPath)) { & $loadCases }
    else { [void]$cmbCases.Items.Add('20261222-0230Z_domain-audit'); $cmbCases.SelectedIndex = 0 }

    $r2 = New-Object System.Windows.Controls.WrapPanel
    $r2.Margin = New-Object System.Windows.Thickness(0, 0, 0, 4)
    $bCreate = New-ModalStyleButton -Text $Strings.dlg_act_case_create -Theme $Theme -Kind 'Primary'
    $bHash   = New-ModalStyleButton -Text $Strings.dlg_act_case_hash -Theme $Theme -Kind 'Normal'
    $bVerify = New-ModalStyleButton -Text $Strings.dlg_act_case_verify -Theme $Theme -Kind 'Normal'
    $bOpen   = New-ModalStyleButton -Text $Strings.dlg_btn_open_folder -Theme $Theme -Kind 'Normal'
    foreach ($b in @($bCreate, $bHash, $bVerify, $bOpen)) { [void]$r2.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($r2)

    $r3 = New-Object System.Windows.Controls.WrapPanel
    $r3.Margin = New-Object System.Windows.Thickness(0, 4, 0, 6)
    [void]$r3.Children.Add((New-ModalLabel -Text $Strings.dlg_lbl_note -Theme $Theme))
    $txtNote = New-ModalInputBox -Theme $Theme -Width 440
    [void]$r3.Children.Add($txtNote)
    $bNote = New-ModalStyleButton -Text $Strings.dlg_act_case_note -Theme $Theme -Kind 'Normal'
    $bNote.Margin = New-Object System.Windows.Thickness(8, 0, 0, 0)
    [void]$r3.Children.Add($bNote)
    [void]$m.State.ActionButtons.Add($bNote)
    [void]$m.Controls.Children.Add($r3)

    $r4 = New-Object System.Windows.Controls.WrapPanel
    $r4.Margin = New-Object System.Windows.Thickness(0, 4, 0, 2)
    [void]$r4.Children.Add((New-ModalLabel -Text $Strings.dlg_lbl_passphrase -Theme $Theme))
    $pwdBox = New-ModalPasswordBox -Theme $Theme -Width 200
    [void]$r4.Children.Add($pwdBox)
    $bZip = New-ModalStyleButton -Text $Strings.dlg_act_case_zip -Theme $Theme -Kind 'Normal'
    $bZip.Margin = New-Object System.Windows.Thickness(12, 0, 8, 8)
    $b7z = New-ModalStyleButton -Text $Strings.dlg_act_case_7z -Theme $Theme -Kind 'Warn'
    foreach ($b in @($bZip, $b7z)) { [void]$r4.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($r4)

    $bCreate.Add_Click({
        $cn = $txtNew.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($cn)) { $m.Log.Text = $Strings.dlg_msg_no_case; return }
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Create -CaseName "{0}" -NoPrompt' -f $cn) -OnComplete { param($rc) & $loadCases }.GetNewClosure()
    }.GetNewClosure())
    $bHash.Add_Click({
        $sel = [string]$cmbCases.SelectedItem
        if ([string]::IsNullOrWhiteSpace($sel)) { $m.Log.Text = $Strings.dlg_msg_no_case; return }
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Hash -CaseName "{0}" -NoPrompt' -f $sel)
    }.GetNewClosure())
    $bVerify.Add_Click({
        $sel = [string]$cmbCases.SelectedItem
        if ([string]::IsNullOrWhiteSpace($sel)) { $m.Log.Text = $Strings.dlg_msg_no_case; return }
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Verify -CaseName "{0}" -NoPrompt' -f $sel)
    }.GetNewClosure())
    $bNote.Add_Click({
        $sel = [string]$cmbCases.SelectedItem
        $nt = $txtNote.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($sel)) { $m.Log.Text = $Strings.dlg_msg_no_case; return }
        if ([string]::IsNullOrWhiteSpace($nt)) { $m.Log.Text = $Strings.dlg_msg_no_note; return }
        $safeNt = $nt.Replace('"', "'")
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action AddNote -CaseName "{0}" -NoteText "{1}" -NoPrompt' -f $sel, $safeNt) -OnComplete { param($rc) if ($rc -eq 0) { $txtNote.Clear() } }.GetNewClosure()
    }.GetNewClosure())
    $bZip.Add_Click({
        $sel = [string]$cmbCases.SelectedItem
        if ([string]::IsNullOrWhiteSpace($sel)) { $m.Log.Text = $Strings.dlg_msg_no_case; return }
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Zip -CaseName "{0}" -NoPrompt' -f $sel)
    }.GetNewClosure())
    $b7z.Add_Click({
        $sel = [string]$cmbCases.SelectedItem
        if ([string]::IsNullOrWhiteSpace($sel)) { $m.Log.Text = $Strings.dlg_msg_no_case; return }
        $pass = $pwdBox.Password
        if ([string]::IsNullOrWhiteSpace($pass)) { $m.Log.Text = $Strings.dlg_msg_no_pass; return }
        $pwdBox.Clear()
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Encrypt7z -CaseName "{0}" -NoPrompt' -f $sel) -EnvVars @{ GULOS_ARCHIVE_PASS = $pass }
    }.GetNewClosure())
    $bOpen.Add_Click({
        if (-not (Test-Path -LiteralPath $casesRoot)) { New-Item -ItemType Directory -Path $casesRoot -Force | Out-Null }
        Start-Process explorer.exe -ArgumentList $casesRoot
    }.GetNewClosure())

    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintMetadataDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Inspect-Metadata.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_metadata -Subtitle $Strings.desc_metadata

    $r1 = New-Object System.Windows.Controls.WrapPanel
    $r1.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
    [void]$r1.Children.Add((New-ModalLabel -Text $Strings.dlg_lbl_file -Theme $Theme))
    $txtFile = New-ModalInputBox -Theme $Theme -Width 440
    [void]$r1.Children.Add($txtFile)
    $bBrowse = New-ModalStyleButton -Text $Strings.dlg_btn_browse -Theme $Theme -Kind 'Normal'
    $bBrowse.Margin = New-Object System.Windows.Thickness(8, 0, 0, 0)
    $bBrowse.Add_Click({
        $ofd = New-Object Microsoft.Win32.OpenFileDialog
        if ($ofd.ShowDialog() -eq $true) { $txtFile.Text = $ofd.FileName }
    }.GetNewClosure())
    [void]$r1.Children.Add($bBrowse)
    [void]$m.Controls.Children.Add($r1)

    $r2 = New-Object System.Windows.Controls.WrapPanel
    $bInsp = New-ModalStyleButton -Text $Strings.dlg_act_meta_inspect -Theme $Theme -Kind 'Primary'
    $bClean = New-ModalStyleButton -Text $Strings.dlg_act_meta_clean -Theme $Theme -Kind 'Normal'
    foreach ($b in @($bInsp, $bClean)) { [void]$r2.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($r2)

    $bInsp.Add_Click({
        $fp = $txtFile.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($fp)) { $m.Log.Text = $Strings.dlg_msg_no_file; return }
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Inspect -FilePath "{0}" -NoPrompt' -f $fp)
    }.GetNewClosure())
    $bClean.Add_Click({
        $fp = $txtFile.Text.Trim()
        if ([string]::IsNullOrWhiteSpace($fp)) { $m.Log.Text = $Strings.dlg_msg_no_file; return }
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Clean -FilePath "{0}" -NoPrompt' -f $fp)
    }.GetNewClosure())

    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintBrowserDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'New-OsintBrowserProfile.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_browser -Subtitle $Strings.desc_browser

    $r1 = New-Object System.Windows.Controls.WrapPanel
    $r1.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
    [void]$r1.Children.Add((New-ModalLabel -Text $Strings.dlg_lbl_browser -Theme $Theme))
    $cmbBr = New-ModalCombo -Theme $Theme -Width 190
    [void]$r1.Children.Add($cmbBr)
    $pl = New-ModalLabel -Text $Strings.dlg_lbl_profile -Theme $Theme
    $pl.Margin = New-Object System.Windows.Thickness(14, 0, 8, 0)
    [void]$r1.Children.Add($pl)
    $txtProf = New-ModalInputBox -Theme $Theme -Text 'case-profile' -Width 175
    [void]$r1.Children.Add($txtProf)
    [void]$m.Controls.Children.Add($r1)

    $r2 = New-Object System.Windows.Controls.WrapPanel
    $chkEph = New-Object System.Windows.Controls.CheckBox
    $chkEph.Content = $Strings.dlg_chk_ephemeral
    $chkEph.Foreground = New-Brush $Theme.TextPrimary
    $chkEph.VerticalAlignment = 'Center'
    $chkEph.Margin = New-Object System.Windows.Thickness(0, 0, 18, 8)
    [void]$r2.Children.Add($chkEph)
    $bLaunch = New-ModalStyleButton -Text $Strings.dlg_act_browser_launch -Theme $Theme -Kind 'Primary'
    [void]$r2.Children.Add($bLaunch)
    [void]$m.State.ActionButtons.Add($bLaunch)
    [void]$m.Controls.Children.Add($r2)

    if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
        $json = Invoke-SilentScriptSync -ScriptPath $scriptPath -Arguments '-ListBrowsers -NoPrompt'
        try {
            foreach ($bn in @(ConvertFrom-JsonArray -Json $json)) { [void]$cmbBr.Items.Add([string]$bn) }
            if ($cmbBr.Items.Count -gt 0) { $cmbBr.SelectedIndex = 0 }
            else { $m.Log.Text = $Strings.dlg_msg_no_browser }
        } catch { }
    } else {
        [void]$cmbBr.Items.Add('LibreWolf')
        $cmbBr.SelectedIndex = 0
    }

    $bLaunch.Add_Click({
        $bn = [string]$cmbBr.SelectedItem
        if ([string]::IsNullOrWhiteSpace($bn)) { $m.Log.Text = $Strings.dlg_msg_no_browser; return }
        $pn = $txtProf.Text.Trim()
        $eph = if ($chkEph.IsChecked) { '-Ephemeral' } else { '' }
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Browser "{0}" -ProfileName "{1}" {2} -NoPrompt' -f $bn, $pn, $eph)
    }.GetNewClosure())

    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintTracesDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Clean-OpsecTraces.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_traces -Subtitle $Strings.desc_traces
    $wp = New-Object System.Windows.Controls.WrapPanel
    foreach ($sp in @(
        @{ Text = $Strings.dlg_act_trace_all;    Act = 'All';       Kind = 'Primary' },
        @{ Text = $Strings.dlg_act_trace_clip;   Act = 'Clipboard'; Kind = 'Normal' },
        @{ Text = $Strings.dlg_act_trace_dns;    Act = 'DnsArp';    Kind = 'Normal' },
        @{ Text = $Strings.dlg_act_trace_recent; Act = 'Recent';    Kind = 'Normal' },
        @{ Text = $Strings.dlg_act_trace_temp;   Act = 'Temp';      Kind = 'Normal' }
    )) {
        $b = New-ModalStyleButton -Text $sp.Text -Theme $Theme -Kind $sp.Kind
        $act = $sp.Act
        $b.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action {0} -NoPrompt' -f $act) -AppendLog }.GetNewClosure())
        [void]$wp.Children.Add($b)
        [void]$m.State.ActionButtons.Add($b)
    }
    [void]$m.Controls.Children.Add($wp)
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintPythonDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Manage-OsintPythonEnv.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_pyenv -Subtitle $Strings.desc_pyenv -Width 820 -Height 600

    $wp = New-Object System.Windows.Controls.WrapPanel
    $wp.Margin = New-Object System.Windows.Thickness(0, 0, 0, 6)
    $bStat  = New-ModalStyleButton -Text $Strings.dlg_act_py_status -Theme $Theme -Kind 'Normal'
    $bSetup = New-ModalStyleButton -Text $Strings.dlg_act_py_setup -Theme $Theme -Kind 'Primary'
    $bInst  = New-ModalStyleButton -Text $Strings.dlg_act_py_install_sel -Theme $Theme -Kind 'Normal'
    $bCore  = New-ModalStyleButton -Text $Strings.dlg_act_py_core -Theme $Theme -Kind 'Normal'
    $bShell = New-ModalStyleButton -Text $Strings.dlg_act_py_shell -Theme $Theme -Kind 'Normal'
    foreach ($b in @($bStat, $bSetup, $bInst, $bCore, $bShell)) { [void]$wp.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($wp)

    $pyGrid = New-Object System.Windows.Controls.Primitives.UniformGrid
    $pyGrid.Columns = 2
    $pyGrid.Margin = New-Object System.Windows.Thickness(0, 2, 0, 6)
    $pyChecks = New-Object System.Collections.Generic.List[object]
    foreach ($pk in @(
        @{ Name = 'sherlock-project'; Label = 'sherlock-project (usernames)' },
        @{ Name = 'maigret';          Label = 'maigret (extended usernames)' },
        @{ Name = 'holehe';           Label = 'holehe (email check)' },
        @{ Name = 'oletools';         Label = 'oletools (Office metadata)' },
        @{ Name = 'dnspython';        Label = 'dnspython (DNS queries)' },
        @{ Name = 'python-whois';     Label = 'python-whois (WHOIS)' },
        @{ Name = 'exifread';         Label = 'exifread (EXIF metadata)' }
    )) {
        $cb = New-Object System.Windows.Controls.CheckBox
        $cb.Content = $pk.Label
        $cb.Tag = $pk.Name
        $cb.Foreground = New-Brush $Theme.TextPrimary
        $cb.FontSize = 11.6
        $cb.Margin = New-Object System.Windows.Thickness(2, 3, 10, 3)
        [void]$pyGrid.Children.Add($cb)
        [void]$pyChecks.Add($cb)
    }
    [void]$m.Controls.Children.Add($pyGrid)

    $bStat.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Status -NoPrompt' }.GetNewClosure())
    $bSetup.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Setup -NoPrompt' }.GetNewClosure())
    $bCore.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action InstallCore -NoPrompt' }.GetNewClosure())
    $bShell.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action OpenShell -NoPrompt' }.GetNewClosure())
    $bInst.Add_Click({
        $sel = @($pyChecks | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
        if ($sel.Count -eq 0) { $m.Log.Text = $Strings.dlg_msg_no_pypkg; return }
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action InstallPackages -PackageNames "{0}" -NoPrompt' -f ($sel -join ','))
    }.GetNewClosure())

    if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
        $m.Window.Add_ContentRendered({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Status -NoPrompt' }.GetNewClosure())
    }
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintAppsDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Manage-Apps.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_apps -Subtitle $Strings.desc_apps -Width 860 -Height 640

    $checkItems = New-Object System.Collections.Generic.List[object]
    $btnRow = New-Object System.Windows.Controls.WrapPanel
    $btnRow.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
    $bInst = New-ModalStyleButton -Text $Strings.dlg_act_apps_install -Theme $Theme -Kind 'Primary'
    $bUpg  = New-ModalStyleButton -Text $Strings.dlg_act_apps_upgrade -Theme $Theme -Kind 'Normal'
    $bRel  = New-ModalStyleButton -Text $Strings.dlg_act_apps_reload -Theme $Theme -Kind 'Normal'
    foreach ($b in @($bInst, $bUpg, $bRel)) { [void]$btnRow.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($btnRow)

    $scroll = New-Object System.Windows.Controls.ScrollViewer
    $scroll.MaxHeight = 205
    $scroll.VerticalScrollBarVisibility = 'Auto'
    $appsGrid = New-Object System.Windows.Controls.Primitives.UniformGrid
    $appsGrid.Columns = 2
    $scroll.Content = $appsGrid
    [void]$m.Controls.Children.Add($scroll)

    $renderApps = {
        param($rows)
        $appsGrid.Children.Clear()
        $checkItems.Clear()
        foreach ($r in $rows) {
            $cell = New-Object System.Windows.Controls.Border
            $cell.Background = New-Brush '#081824'
            $cell.BorderBrush = New-Brush $Theme.BorderSubtle
            $cell.BorderThickness = New-Object System.Windows.Thickness(1)
            $cell.CornerRadius = New-Object System.Windows.CornerRadius(6)
            $cell.Padding = New-Object System.Windows.Thickness(9, 6, 9, 6)
            $cell.Margin = New-Object System.Windows.Thickness(0, 0, 8, 6)

            $g = New-Object System.Windows.Controls.Grid
            $c0 = New-Object System.Windows.Controls.ColumnDefinition; $c0.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
            $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = [System.Windows.GridLength]::Auto
            [void]$g.ColumnDefinitions.Add($c0); [void]$g.ColumnDefinitions.Add($c1)

            $cb = New-Object System.Windows.Controls.CheckBox
            $cb.Content = ("{0} ({1})" -f $r.Name, $r.Group)
            $cb.Foreground = New-Brush $Theme.TextPrimary
            $cb.FontSize = 11.4
            $cb.VerticalAlignment = 'Center'
            $cb.Tag = [string]$r.Id
            [System.Windows.Controls.Grid]::SetColumn($cb, 0)
            [void]$g.Children.Add($cb)

            $badge = New-Object System.Windows.Controls.TextBlock
            $badge.Text = if ($r.Installed) { $Strings.dlg_badge_installed } else { $Strings.dlg_badge_absent }
            $badge.FontSize = 10.2
            $badge.FontWeight = 'SemiBold'
            $badge.Foreground = New-Brush $(if ($r.Installed) { $Theme.StatusOk } else { $Theme.TextMuted })
            $badge.Margin = New-Object System.Windows.Thickness(8, 0, 0, 0)
            $badge.VerticalAlignment = 'Center'
            [System.Windows.Controls.Grid]::SetColumn($badge, 1)
            [void]$g.Children.Add($badge)

            $cell.Child = $g
            [void]$appsGrid.Children.Add($cell)
            [void]$checkItems.Add($cb)
        }
    }

    $loadApps = {
        $json = Invoke-SilentScriptSync -ScriptPath $scriptPath -Arguments '-JsonList -NoPrompt'
        try {
            $parsed = $json | ConvertFrom-Json
            & $renderApps $parsed
        } catch {
            $m.Log.Text = 'Could not load package list.'
        }
    }

    if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
        $m.Window.Add_ContentRendered({ & $loadApps }.GetNewClosure())
    } else {
        $sample = @(
            @{ Id = 'MullvadVPN.MullvadBrowser'; Name = 'Mullvad Browser'; Group = 'Browser'; Installed = $false },
            @{ Id = 'TorProject.TorBrowser'; Name = 'Tor Browser'; Group = 'Browser'; Installed = $false },
            @{ Id = 'WireGuard.WireGuard'; Name = 'WireGuard'; Group = 'VPN'; Installed = $true },
            @{ Id = 'GuloLab/CROW'; Name = 'CROW (GuloLab GitHub)'; Group = 'Capture'; Installed = $true },
            @{ Id = 'Insecure.Nmap'; Name = 'Nmap'; Group = 'Network'; Installed = $false },
            @{ Id = 'OliverBetz.ExifTool'; Name = 'ExifTool'; Group = 'Metadata'; Installed = $false }
        )
        & $renderApps $sample
    }

    $bRel.Add_Click({ & $loadApps }.GetNewClosure())
    $bUpg.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-UpgradeAll -NoPrompt' -MarksMutated -OnComplete { param($rc) & $loadApps }.GetNewClosure() }.GetNewClosure())
    $bInst.Add_Click({
        $selected = @($checkItems | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag })
        if ($selected.Count -eq 0) { $m.Log.Text = $Strings.dlg_msg_no_apps; return }
        $csv = $selected -join ','
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-InstallIds "{0}" -NoPrompt' -f $csv) -MarksMutated -OnComplete { param($rc) & $loadApps }.GetNewClosure()
    }.GetNewClosure())

    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintBrandingDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Toggle-Branding.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_branding -Subtitle $Strings.desc_branding

    $r1 = New-Object System.Windows.Controls.WrapPanel
    $r1.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
    [void]$r1.Children.Add((New-ModalLabel -Text $Strings.dlg_lbl_resolution -Theme $Theme))
    $cmbRes = New-ModalCombo -Theme $Theme -Width 160
    foreach ($p in @('Auto', 'FHD', '2K', '4K', 'Wide', 'UltraWide')) { [void]$cmbRes.Items.Add($p) }
    $cmbRes.SelectedIndex = 0
    [void]$r1.Children.Add($cmbRes)
    [void]$m.Controls.Children.Add($r1)

    $r2 = New-Object System.Windows.Controls.WrapPanel
    $bAll  = New-ModalStyleButton -Text $Strings.dlg_act_brand_apply -Theme $Theme -Kind 'Primary'
    $bWp   = New-ModalStyleButton -Text $Strings.dlg_act_brand_wp -Theme $Theme -Kind 'Normal'
    $bLock = New-ModalStyleButton -Text $Strings.dlg_act_brand_lock -Theme $Theme -Kind 'Normal'
    $bAcc  = New-ModalStyleButton -Text $Strings.dlg_act_brand_accent -Theme $Theme -Kind 'Normal'
    $bClr  = New-ModalStyleButton -Text $Strings.dlg_act_brand_clear -Theme $Theme -Kind 'Warn'
    $bAll.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Apply -Preset {0} -NoPrompt' -f [string]$cmbRes.SelectedItem) }.GetNewClosure())
    $bWp.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action ApplyWallpaper -Preset {0} -NoPrompt' -f [string]$cmbRes.SelectedItem) }.GetNewClosure())
    $bLock.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action ApplyLockscreen -Preset {0} -NoPrompt' -f [string]$cmbRes.SelectedItem) }.GetNewClosure())
    $bAcc.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action ApplyAccent -NoPrompt' }.GetNewClosure())
    $bClr.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action ClearLockscreen -NoPrompt' }.GetNewClosure())
    foreach ($b in @($bAll, $bWp, $bLock, $bAcc, $bClr)) { [void]$r2.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($r2)
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-OsintRestoreDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Restore-Baseline.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_restore -Subtitle $Strings.desc_restore -WarningText $Strings.dlg_warn_restore
    $wp = New-Object System.Windows.Controls.WrapPanel
    foreach ($sp in @(
        @{ Text = $Strings.dlg_act_rest_all;     Act = 'All';           Kind = 'Danger'; Confirm = $Strings.dlg_confirm_restore_all },
        @{ Text = $Strings.dlg_act_rest_ks;      Act = 'KillSwitch';    Kind = 'Normal'; Confirm = '' },
        @{ Text = $Strings.dlg_act_rest_mac;     Act = 'Mac';           Kind = 'Normal'; Confirm = '' },
        @{ Text = $Strings.dlg_act_rest_tz;      Act = 'Timezone';      Kind = 'Normal'; Confirm = '' },
        @{ Text = $Strings.dlg_act_rest_dns;     Act = 'Dns';           Kind = 'Normal'; Confirm = '' },
        @{ Text = $Strings.dlg_act_rest_netprof; Act = 'NetProfiles';   Kind = 'Normal'; Confirm = '' },
        @{ Text = $Strings.dlg_act_rest_sys;     Act = 'System';        Kind = 'Normal'; Confirm = '' },
        @{ Text = $Strings.dlg_act_rest_app;     Act = 'Appearance';    Kind = 'Normal'; Confirm = '' },
        @{ Text = $Strings.dlg_act_rest_win;     Act = 'SystemRestore'; Kind = 'Warn';   Confirm = '' }
    )) {
        $b = New-ModalStyleButton -Text $sp.Text -Theme $Theme -Kind $sp.Kind
        $act = $sp.Act
        $confMsg = $sp.Confirm
        $b.Add_Click({
            if (-not [string]::IsNullOrWhiteSpace($confMsg)) {
                if (-not (Confirm-ModalAction -Owner $m.Window -Strings $Strings -Message $confMsg)) { return }
            }
            Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action {0} -NoPrompt' -f $act) -MarksMutated
        }.GetNewClosure())
        [void]$wp.Children.Add($b)
        [void]$m.State.ActionButtons.Add($b)
    }
    [void]$m.Controls.Children.Add($wp)
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}
