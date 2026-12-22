# GulOS FOR WINDOWS Toolkit - Native WPF Modal Dialogs (NoConsole, Async)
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

function New-ModalCombo {
    param([hashtable]$Theme, [int]$Width = 220)
    $cb = New-Object System.Windows.Controls.ComboBox
    $cb.Width = $Width
    $cb.FontSize = 12
    $cb.Foreground = New-Brush $Theme.TextPrimary
    $cb.Background = New-Brush '#0D0916'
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
          <Border x:Name="tbBd" Background="#0D0916" BorderBrush="__BORDER__" BorderThickness="1" CornerRadius="6" Padding="10,6">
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

function Confirm-ModalAction {
    param([System.Windows.Window]$Owner, [pscustomobject]$Strings, [string]$Message)
    $res = [System.Windows.MessageBox]::Show($Owner, $Message, $Strings.dlg_confirm_title, [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
    return ($res -eq [System.Windows.MessageBoxResult]::Yes)
}

function New-ModalLabel {
    param([string]$Text, [hashtable]$Theme)
    $l = New-Object System.Windows.Controls.TextBlock
    $l.Text = $Text
    $l.FontSize = 11.8
    $l.Foreground = New-Brush $Theme.TextMuted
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

      <Border Grid.Row="5" Margin="20,4,20,14" CornerRadius="8" Background="#0D0916" BorderBrush="__BORDER__" BorderThickness="1">
        <TextBox x:Name="DlgLog" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"
                 HorizontalScrollBarVisibility="Auto" Background="Transparent" BorderThickness="0"
                 Foreground="#F5E9DC" FontFamily="Consolas" FontSize="11.8" Padding="12,10"/>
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
        Writing = $false
    })

    $win.Add_Closing({
        param($src, $e)
        # Closing kills the running script: never do that silently halfway through a change
        if ($state.Running -and $state.Writing -and
            -not (Confirm-ModalAction -Owner $win -Strings $Strings -Message $Strings.dlg_confirm_close_running)) {
            $e.Cancel = $true
            return
        }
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
        [scriptblock]$OnComplete = $null
    )
    if ($Modal.State.Running) { return }
    if (-not (Test-Path -LiteralPath $ScriptPath)) {
        $Modal.Log.Text = ("Script not found: {0}" -f $ScriptPath)
        return
    }
    if (-not $AppendLog) { $Modal.Log.Clear() }
    $Modal.State.Running = $true
    $Modal.State.Writing = [bool]$MarksMutated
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

function Show-WinAuditDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [ValidateSet('Audit', 'Compare', 'Drift')][string]$Mode = 'Audit', [string]$BeforeJson = '', [string]$PreviewPath = '')
    $title = if ($Mode -eq 'Compare') { $Strings.btn_compare } elseif ($Mode -eq 'Drift') { $Strings.btn_drift } else { $Strings.btn_audit }
    $sub   = if ($Mode -eq 'Compare') { $Strings.desc_compare } elseif ($Mode -eq 'Drift') { $Strings.desc_drift } else { $Strings.desc_audit }
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $title -Subtitle $sub

    $wp = New-Object System.Windows.Controls.WrapPanel
    $btnRun = New-ModalStyleButton -Text $Strings.btn_refresh -Theme $Theme -Kind 'Primary'
    [void]$wp.Children.Add($btnRun)
    [void]$m.State.ActionButtons.Add($btnRun)

    if ($Mode -eq 'Drift') {
        $scriptPath = Join-Path $ToolkitDir 'Check-Drift.ps1'
        $btnRun.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-CheckOnly -NoPrompt' }.GetNewClosure())
        $btnRe = New-ModalStyleButton -Text $Strings.dlg_btn_reapply -Theme $Theme -Kind 'Warn'
        $btnRe.Add_Click({
            if (-not (Confirm-ModalAction -Owner $m.Window -Strings $Strings -Message $Strings.dlg_confirm_drift_reapply)) { return }
            Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Reapply -NoPrompt' -MarksMutated
        }.GetNewClosure())
        [void]$wp.Children.Add($btnRe)
        [void]$m.State.ActionButtons.Add($btnRe)
        [void]$m.Controls.Children.Add($wp)
        if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
            $m.Window.Add_ContentRendered({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-CheckOnly -NoPrompt' }.GetNewClosure())
        }
    } else {
        $scriptPath = Join-Path $ToolkitDir 'Audit-System.ps1'
        $argsStr = if ($Mode -eq 'Compare') { ('-CompareWith "{0}" -NoPrompt' -f $BeforeJson) } else { '-NoPrompt' }
        $btnRun.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments $argsStr }.GetNewClosure())
        [void]$m.Controls.Children.Add($wp)
        if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
            $m.Window.Add_ContentRendered({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments $argsStr }.GetNewClosure())
        }
    }
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-WinVbsDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Toggle-VBS.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_vbs -Subtitle $Strings.desc_vbs -WarningText $Strings.dlg_warn_vbs
    $wp = New-Object System.Windows.Controls.WrapPanel
    $bOn  = New-ModalStyleButton -Text $Strings.dlg_act_vbs_on -Theme $Theme -Kind 'Primary'
    $bOff = New-ModalStyleButton -Text $Strings.dlg_act_vbs_off -Theme $Theme -Kind 'Warn'
    $bOn.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Enable -NoPrompt' -MarksMutated }.GetNewClosure())
    $bOff.Add_Click({
        if (-not (Confirm-ModalAction -Owner $m.Window -Strings $Strings -Message $Strings.dlg_confirm_vbs_off)) { return }
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Disable -NoPrompt' -MarksMutated
    }.GetNewClosure())
    foreach ($b in @($bOn, $bOff)) { [void]$wp.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($wp)
    if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
        $m.Window.Add_ContentRendered({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Status -NoPrompt' }.GetNewClosure())
    }
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-WinWuDriversDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Toggle-WUDrivers.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_wudrivers -Subtitle $Strings.desc_wudrivers
    $wp = New-Object System.Windows.Controls.WrapPanel
    $bBlk = New-ModalStyleButton -Text $Strings.dlg_act_wu_block -Theme $Theme -Kind 'Primary'
    $bAlw = New-ModalStyleButton -Text $Strings.dlg_act_wu_allow -Theme $Theme -Kind 'Normal'
    $bBlk.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Block -NoPrompt' -MarksMutated }.GetNewClosure())
    $bAlw.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Allow -NoPrompt' -MarksMutated }.GetNewClosure())
    foreach ($b in @($bBlk, $bAlw)) { [void]$wp.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($wp)
    if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
        $m.Window.Add_ContentRendered({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Status -NoPrompt' }.GetNewClosure())
    }
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-WinMpoDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Toggle-MPO.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_mpo -Subtitle $Strings.desc_mpo -WarningText $Strings.dlg_warn_mpo
    $wp = New-Object System.Windows.Controls.WrapPanel
    $bOff = New-ModalStyleButton -Text $Strings.dlg_act_mpo_off -Theme $Theme -Kind 'Primary'
    $bOn  = New-ModalStyleButton -Text $Strings.dlg_act_mpo_on -Theme $Theme -Kind 'Normal'
    $bOff.Add_Click({
        if (-not (Confirm-ModalAction -Owner $m.Window -Strings $Strings -Message $Strings.dlg_confirm_mpo_off)) { return }
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Disable -NoPrompt' -MarksMutated
    }.GetNewClosure())
    $bOn.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Enable -NoPrompt' -MarksMutated }.GetNewClosure())
    foreach ($b in @($bOff, $bOn)) { [void]$wp.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($wp)
    if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
        $m.Window.Add_ContentRendered({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Status -NoPrompt' }.GetNewClosure())
    }
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-WinPeripheralsDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Toggle-Peripherals.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_peripherals -Subtitle $Strings.desc_peripherals
    $wp = New-Object System.Windows.Controls.WrapPanel
    $bSp = New-ModalStyleButton -Text $Strings.dlg_act_spooler -Theme $Theme -Kind 'Primary'
    $bBt = New-ModalStyleButton -Text $Strings.dlg_act_bt -Theme $Theme -Kind 'Normal'
    $bSr = New-ModalStyleButton -Text $Strings.dlg_act_search -Theme $Theme -Kind 'Normal'
    $bSp.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action ToggleSpooler -NoPrompt' -AppendLog -MarksMutated }.GetNewClosure())
    $bBt.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action ToggleBluetooth -NoPrompt' -AppendLog -MarksMutated }.GetNewClosure())
    $bSr.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action ToggleSearch -NoPrompt' -AppendLog -MarksMutated }.GetNewClosure())
    foreach ($b in @($bSp, $bBt, $bSr)) { [void]$wp.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($wp)
    if ([string]::IsNullOrWhiteSpace($PreviewPath)) {
        $m.Window.Add_ContentRendered({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action Status -NoPrompt' }.GetNewClosure())
    } else {
        $m.Log.Text = "Print Spooler    (Spooler): Automatic / Running`r`nBluetooth        (bthserv): Manual / Stopped`r`nWindows Search   (WSearch): Automatic / Running`r`n"
    }
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-WinBrandingDialog {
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
    $bAll = New-ModalStyleButton -Text $Strings.dlg_act_brand_apply -Theme $Theme -Kind 'Primary'
    $bWp  = New-ModalStyleButton -Text $Strings.dlg_act_brand_wp -Theme $Theme -Kind 'Normal'
    $bClr = New-ModalStyleButton -Text $Strings.dlg_act_brand_clear -Theme $Theme -Kind 'Warn'
    $bAll.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action Apply -Preset {0} -NoPrompt' -f [string]$cmbRes.SelectedItem) -MarksMutated }.GetNewClosure())
    $bWp.Add_Click({ Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action ApplyWallpaper -Preset {0} -NoPrompt' -f [string]$cmbRes.SelectedItem) -MarksMutated }.GetNewClosure())
    $bClr.Add_Click({
        if (-not (Confirm-ModalAction -Owner $m.Window -Strings $Strings -Message $Strings.dlg_confirm_brand_clear)) { return }
        Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments '-Action ClearLockscreen -NoPrompt' -MarksMutated
    }.GetNewClosure())
    foreach ($b in @($bAll, $bWp, $bClr)) { [void]$r2.Children.Add($b); [void]$m.State.ActionButtons.Add($b) }
    [void]$m.Controls.Children.Add($r2)
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}

function Show-WinAppsDialog {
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
            $cell.Background = New-Brush '#161024'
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
            @{ Id = 'M2Team.NanaZip'; Name = 'NanaZip'; Group = 'Essential'; Installed = $true },
            @{ Id = 'Microsoft.PowerToys'; Name = 'PowerToys'; Group = 'Power User'; Installed = $false },
            @{ Id = 'GuloLab/CROW'; Name = 'CROW (GuloLab GitHub)'; Group = 'Capture'; Installed = $true },
            @{ Id = 'VideoLAN.VLC'; Name = 'VLC media player'; Group = 'Media'; Installed = $false },
            @{ Id = 'Mozilla.Firefox'; Name = 'Mozilla Firefox'; Group = 'Browser'; Installed = $true },
            @{ Id = 'KeePassXCTeam.KeePassXC'; Name = 'KeePassXC'; Group = 'Security'; Installed = $false }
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

function Show-WinRestoreDialog {
    param($Owner, $ToolkitDir, $Theme, $Strings, [string]$PreviewPath = '')
    $scriptPath = Join-Path $ToolkitDir 'Restore-Baseline.ps1'
    $m = New-ThemedModal -Owner $Owner -Theme $Theme -Strings $Strings -Title $Strings.btn_restore -Subtitle $Strings.desc_restore -WarningText $Strings.dlg_warn_restore
    $wp = New-Object System.Windows.Controls.WrapPanel
    foreach ($sp in @(
        @{ Text = $Strings.dlg_act_rest_all;   Act = 'All';           Kind = 'Danger' },
        @{ Text = $Strings.dlg_act_rest_svc;   Act = 'Services';      Kind = 'Normal' },
        @{ Text = $Strings.dlg_act_rest_tasks; Act = 'Tasks';         Kind = 'Normal' },
        @{ Text = $Strings.dlg_act_rest_power; Act = 'Power';         Kind = 'Normal' },
        @{ Text = $Strings.dlg_act_rest_dns;   Act = 'Dns';           Kind = 'Normal' },
        @{ Text = $Strings.dlg_act_rest_reg;   Act = 'Registry';      Kind = 'Normal' },
        @{ Text = $Strings.dlg_act_rest_app;   Act = 'Appearance';    Kind = 'Normal' },
        @{ Text = $Strings.dlg_act_rest_win;   Act = 'SystemRestore'; Kind = 'Warn' }
    )) {
        $b = New-ModalStyleButton -Text $sp.Text -Theme $Theme -Kind $sp.Kind
        $act = $sp.Act
        $b.Add_Click({
            $confirmMsg = if ($act -eq 'All') {
                $Strings.dlg_confirm_rest_all
            } elseif ($act -eq 'SystemRestore') {
                $Strings.dlg_confirm_rest_win
            } else {
                $Strings.dlg_confirm_rest_item
            }
            if (-not (Confirm-ModalAction -Owner $m.Window -Strings $Strings -Message $confirmMsg)) { return }
            Invoke-ModalScript -Modal $m -ScriptPath $scriptPath -Arguments ('-Action {0} -NoPrompt' -f $act) -MarksMutated
        }.GetNewClosure())
        [void]$wp.Children.Add($b)
        [void]$m.State.ActionButtons.Add($b)
    }
    [void]$m.Controls.Children.Add($wp)
    return Show-ModalWindow -Modal $m -PreviewPath $PreviewPath
}
