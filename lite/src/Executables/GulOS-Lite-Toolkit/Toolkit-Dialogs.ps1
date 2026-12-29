# GulOS Lite Toolkit - Native WPF Modal Dialogs (NoConsole, Async)
# PowerShell 5.1 strict, pure ASCII.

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
    param([string]$Text, [hashtable]$Theme, [string]$Kind = 'Normal')
    $bg = $Theme.BtnSlate
    $fg = $Theme.TextPrimary
    $bd = $Theme.BorderSubtle
    $fw = 'Normal'
    if ($Kind -eq 'Primary') {
        $bg = $Theme.Accent; $fg = $Theme.BgNight; $bd = $Theme.Accent; $fw = 'Bold'
    } elseif ($Kind -eq 'Danger') {
        $bg = '#451A1E'; $fg = '#FCA5A5'; $bd = $Theme.StatusBad; $fw = 'SemiBold'
    } elseif ($Kind -eq 'Warn') {
        $bg = '#3F2B0D'; $fg = '#FDE68A'; $bd = $Theme.StatusWarn; $fw = 'SemiBold'
    }
    $btn = New-Object System.Windows.Controls.Button
    $btn.Content = $Text
    $btn.Background = New-LiteBrush $bg
    $btn.Foreground = New-LiteBrush $fg
    $btn.BorderBrush = New-LiteBrush $bd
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
    param([hashtable]$Theme, [int]$Width = 250)
    $cb = New-Object System.Windows.Controls.ComboBox
    $cb.Width = $Width
    $cb.FontSize = 12
    $cb.Foreground = New-LiteBrush $Theme.TextPrimary
    $cb.Background = New-LiteBrush $Theme.BgNight
    $cb.BorderBrush = New-LiteBrush $Theme.BorderSubtle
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
          <Border x:Name="tbBd" Background="__BG__" BorderBrush="__BORDER__" BorderThickness="1" CornerRadius="6" Padding="10,6">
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
        Replace('__BG__', $Theme.BgNight).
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

function Invoke-ModalScriptAsync {
    param(
        [Parameter(Mandatory = $true)][string]$ScriptPath,
        [string[]]$ScriptArgs = @(),
        [Parameter(Mandatory = $true)][System.Windows.Controls.TextBox]$LogBox,
        [Parameter(Mandatory = $true)][System.Windows.Controls.TextBlock]$StatusText,
        [Parameter(Mandatory = $true)][System.Windows.Controls.Button]$RunButton,
        [pscustomobject]$Strings
    )
    $LogBox.Clear()
    $StatusText.Text = $Strings.dlg_status_running
    $RunButton.IsEnabled = $false

    $argList = New-Object System.Collections.Generic.List[string]
    $argList.Add('-NoProfile')
    $argList.Add('-ExecutionPolicy')
    $argList.Add('Bypass')
    $argList.Add('-File')
    $argList.Add(('"{0}"' -f $ScriptPath))
    foreach ($a in $ScriptArgs) {
        if ($a -match '\s') { $argList.Add(('"{0}"' -f $a)) } else { $argList.Add($a) }
    }

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'powershell.exe'
    $psi.Arguments = ($argList -join ' ')
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi

    $outSb = New-Object System.Collections.Concurrent.ConcurrentQueue[string]
    $null = Register-ObjectEvent -InputObject $proc -EventName OutputDataReceived -Action {
        if ($null -ne $EventArgs.Data) { $Event.MessageData.Enqueue([string]$EventArgs.Data) }
    } -MessageData $outSb
    $null = Register-ObjectEvent -InputObject $proc -EventName ErrorDataReceived -Action {
        if ($null -ne $EventArgs.Data) { $Event.MessageData.Enqueue('[ERR] ' + [string]$EventArgs.Data) }
    } -MessageData $outSb

    [void]$proc.Start()
    $proc.BeginOutputReadLine()
    $proc.BeginErrorReadLine()

    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(120)
    $timer.Add_Tick({
        $line = $null
        while ($outSb.TryDequeue([ref]$line)) {
            $clean = Remove-ConsoleNoise -Line $line
            if ($null -ne $clean) {
                $LogBox.AppendText($clean + "`r`n")
                $LogBox.ScrollToEnd()
            }
        }
        if ($proc.HasExited) {
            $timer.Stop()
            Start-Sleep -Milliseconds 80
            while ($outSb.TryDequeue([ref]$line)) {
                $clean = Remove-ConsoleNoise -Line $line
                if ($null -ne $clean) { $LogBox.AppendText($clean + "`r`n") }
            }
            $LogBox.ScrollToEnd()
            $StatusText.Text = if ($proc.ExitCode -eq 0) { $Strings.dlg_status_done } else { $Strings.dlg_status_error }
            $RunButton.IsEnabled = $true
            $proc.Dispose()
        }
    }.GetNewClosure())
    $timer.Start()
}

function Build-LiteModalWindow {
    param(
        [Parameter(Mandatory = $true)][string]$ModalId,
        [System.Windows.Window]$Owner,
        [Parameter(Mandatory = $true)][pscustomobject]$Strings,
        [Parameter(Mandatory = $true)][hashtable]$Theme,
        [Parameter(Mandatory = $true)][string]$ToolkitDir,
        [switch]$SkipAutoRun
    )
    $title = ''
    $desc = ''
    $scriptName = ''
    $labelText = ''
    $items = @()
    $argBuilder = $null
    $confirmBuilder = $null

    switch ($ModalId) {
        'audit' {
            $title = $Strings.card_audit_title; $desc = $Strings.card_audit_desc
            $scriptName = 'Audit-System.ps1'
            $argBuilder = { @('-NoPrompt') }
        }
        'drift' {
            $title = $Strings.card_drift_title; $desc = $Strings.card_drift_desc
            $scriptName = 'Check-Drift.ps1'
            $argBuilder = { @('-CheckOnly', '-NoPrompt') }
        }
        'storage' {
            $title = $Strings.card_storage_title; $desc = $Strings.card_storage_desc
            $scriptName = 'Manage-Storage.ps1'
            $labelText = $Strings.dlg_lbl_action
            $items = @('Status', 'CleanCaches', 'CompactOn', 'CompactOff', 'HiberOff', 'HiberOn')
            $argBuilder = { param($sel) @('-Action', $sel, '-NoPrompt') }
            $confirmBuilder = {
                param($sel, $s)
                if ($sel -eq 'HiberOff') { return $s.dlg_confirm_hiber_off }
                if ($sel -in @('CompactOn', 'CompactOff')) { return $s.dlg_confirm_compact }
                return ''
            }
        }
        'visuals' {
            $title = $Strings.card_visuals_title; $desc = $Strings.card_visuals_desc
            $scriptName = 'Toggle-Visuals.ps1'
            $labelText = $Strings.dlg_lbl_action
            $items = @('Status', 'Lite', 'Ultra', 'Default')
            $argBuilder = { param($sel) @('-Action', $sel, '-NoPrompt') }
        }
        'services' {
            $title = $Strings.card_services_title; $desc = $Strings.card_services_desc
            $scriptName = 'Toggle-Services.ps1'
            $labelText = $Strings.dlg_lbl_service
            $items = @('Status', 'WSearch', 'SysMain', 'Spooler', 'bthserv')
            $argBuilder = { param($sel) @('-Service', $sel, '-NoPrompt') }
        }
        'wudrivers' {
            $title = $Strings.card_wudrivers_title; $desc = $Strings.card_wudrivers_desc
            $scriptName = 'Toggle-WUDrivers.ps1'
            $labelText = $Strings.dlg_lbl_action
            $items = @('Status', 'Exclude', 'Include')
            $argBuilder = { param($sel) @('-Action', $sel, '-NoPrompt') }
        }
        'mpo' {
            $title = $Strings.card_mpo_title; $desc = $Strings.card_mpo_desc
            $scriptName = 'Toggle-MPO.ps1'
            $labelText = $Strings.dlg_lbl_action
            $items = @('Status', 'Disable', 'Enable')
            $argBuilder = { param($sel) @('-Action', $sel, '-NoPrompt') }
        }
        'apps' {
            $title = $Strings.card_apps_title; $desc = $Strings.card_apps_desc
            $scriptName = 'Manage-Apps.ps1'
            $labelText = $Strings.dlg_lbl_app
            $items = @('7Zip', 'SumatraPDF', 'NotepadPP', 'WizTree', 'VLC', 'mpv', 'Firefox', 'Brave', 'LibreWolf', 'CROW')
            $argBuilder = { param($sel) @('-Install', $sel, '-NoPrompt') }
        }
        'branding' {
            $title = $Strings.card_branding_title; $desc = $Strings.card_branding_desc
            $scriptName = 'Toggle-Branding.ps1'
            $labelText = $Strings.dlg_lbl_preset
            $items = @('Auto', 'FHD', '2K', '4K', 'Wide', 'UltraWide')
            $argBuilder = { param($sel) @('-Mode', 'All', '-Resolution', $sel, '-NoPrompt') }
        }
        'restore' {
            $title = $Strings.card_restore_title; $desc = $Strings.card_restore_desc
            $scriptName = 'Restore-Baseline.ps1'
            $labelText = $Strings.dlg_lbl_scope
            $items = @('All', 'Registry', 'Appearance', 'Services', 'Tasks', 'Dns', 'Storage')
            $argBuilder = { param($sel) @('-Scope', $sel, '-NoPrompt') }
            $confirmBuilder = { param($sel, $s) $s.dlg_confirm_restore }
        }
    }

    $win = New-Object System.Windows.Window
    $win.Title = ("{0} - {1}" -f $Strings.app_title, $title)
    $win.Width = 680
    $win.Height = 470
    $win.Background = New-LiteBrush $Theme.BgNight
    $win.WindowStartupLocation = if ($null -ne $Owner) { 'CenterOwner' } else { 'CenterScreen' }
    if ($null -ne $Owner) { $win.Owner = $Owner }
    $win.ResizeMode = 'CanResizeWithGrip'

    $root = New-Object System.Windows.Controls.Grid
    $root.Margin = New-Object System.Windows.Thickness(18)
    for ($i = 0; $i -lt 4; $i++) {
        $rd = New-Object System.Windows.Controls.RowDefinition
        $rd.Height = if ($i -eq 2) { New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star) } else { [System.Windows.GridLength]::Auto }
        $root.RowDefinitions.Add($rd) | Out-Null
    }

    # Header
    $hdr = New-Object System.Windows.Controls.StackPanel
    $hdr.Margin = New-Object System.Windows.Thickness(0, 0, 0, 12)
    $tBlock = New-Object System.Windows.Controls.TextBlock
    $tBlock.Text = $title
    $tBlock.FontSize = 18
    $tBlock.FontWeight = 'Bold'
    $tBlock.Foreground = New-LiteBrush $Theme.Accent
    $dBlock = New-Object System.Windows.Controls.TextBlock
    $dBlock.Text = $desc
    $dBlock.FontSize = 12
    $dBlock.Foreground = New-LiteBrush $Theme.TextMuted
    $dBlock.Margin = New-Object System.Windows.Thickness(0, 3, 0, 0)
    $hdr.Children.Add($tBlock) | Out-Null
    $hdr.Children.Add($dBlock) | Out-Null
    [System.Windows.Controls.Grid]::SetRow($hdr, 0)
    $root.Children.Add($hdr) | Out-Null

    # Controls bar
    $ctrl = New-Object System.Windows.Controls.StackPanel
    $ctrl.Orientation = 'Horizontal'
    $ctrl.Margin = New-Object System.Windows.Thickness(0, 0, 0, 12)
    $combo = $null
    if ($items.Count -gt 0) {
        $lbl = New-Object System.Windows.Controls.TextBlock
        $lbl.Text = $labelText
        $lbl.Foreground = New-LiteBrush $Theme.TextPrimary
        $lbl.VerticalAlignment = 'Center'
        $lbl.Margin = New-Object System.Windows.Thickness(0, 0, 10, 0)
        $ctrl.Children.Add($lbl) | Out-Null

        $combo = New-ModalCombo -Theme $Theme -Width 250
        foreach ($it in $items) { [void]$combo.Items.Add($it) }
        $combo.SelectedIndex = 0
        $ctrl.Children.Add($combo) | Out-Null
    }
    [System.Windows.Controls.Grid]::SetRow($ctrl, 1)
    $root.Children.Add($ctrl) | Out-Null

    # Log Box
    $logBorder = New-Object System.Windows.Controls.Border
    $logBorder.Background = New-LiteBrush $Theme.PanelDark
    $logBorder.BorderBrush = New-LiteBrush $Theme.BorderSubtle
    $logBorder.BorderThickness = New-Object System.Windows.Thickness(1)
    $logBorder.CornerRadius = New-Object System.Windows.CornerRadius(6)
    $logBox = New-Object System.Windows.Controls.TextBox
    $logBox.IsReadOnly = $true
    $logBox.AcceptsReturn = $true
    $logBox.TextWrapping = 'Wrap'
    $logBox.VerticalScrollBarVisibility = 'Auto'
    $logBox.Background = [System.Windows.Media.Brushes]::Transparent
    $logBox.BorderThickness = New-Object System.Windows.Thickness(0)
    $logBox.Foreground = New-LiteBrush $Theme.AccentSecondary
    $logBox.FontFamily = New-Object System.Windows.Media.FontFamily('Consolas')
    $logBox.FontSize = 11.5
    $logBox.Padding = New-Object System.Windows.Thickness(10)
    $logBorder.Child = $logBox
    [System.Windows.Controls.Grid]::SetRow($logBorder, 2)
    $root.Children.Add($logBorder) | Out-Null

    # Footer
    $ftr = New-Object System.Windows.Controls.DockPanel
    $ftr.Margin = New-Object System.Windows.Thickness(0, 12, 0, 0)
    $statusText = New-Object System.Windows.Controls.TextBlock
    $statusText.Text = $Strings.dlg_status_ready
    $statusText.Foreground = New-LiteBrush $Theme.TextMuted
    $statusText.VerticalAlignment = 'Center'
    [System.Windows.Controls.DockPanel]::SetDock($statusText, 'Left')
    $ftr.Children.Add($statusText) | Out-Null

    $btnPanel = New-Object System.Windows.Controls.StackPanel
    $btnPanel.Orientation = 'Horizontal'
    $btnPanel.HorizontalAlignment = 'Right'
    $runKind = if ($ModalId -eq 'restore') { 'Danger' } else { 'Primary' }
    $runBtn = New-ModalStyleButton -Text $Strings.btn_run -Theme $Theme -Kind $runKind
    $closeBtn = New-ModalStyleButton -Text $Strings.btn_close -Theme $Theme -Kind 'Normal'
    $closeBtn.Margin = New-Object System.Windows.Thickness(0, 0, 0, 0)
    $btnPanel.Children.Add($runBtn) | Out-Null
    $btnPanel.Children.Add($closeBtn) | Out-Null
    [System.Windows.Controls.DockPanel]::SetDock($btnPanel, 'Right')
    $ftr.Children.Add($btnPanel) | Out-Null
    [System.Windows.Controls.Grid]::SetRow($ftr, 3)
    $root.Children.Add($ftr) | Out-Null

    $win.Content = $root
    $scriptPath = Join-Path $ToolkitDir $scriptName

    $runBtn.Add_Click({
        $sel = if ($null -ne $combo) { [string]$combo.SelectedItem } else { '' }
        if ($null -ne $confirmBuilder) {
            $cMsg = & $confirmBuilder $sel $Strings
            if (-not [string]::IsNullOrWhiteSpace($cMsg)) {
                if (-not (Confirm-ModalAction -Owner $win -Strings $Strings -Message $cMsg)) { return }
            }
        }
        $sArgs = @(& $argBuilder $sel)
        Invoke-ModalScriptAsync -ScriptPath $scriptPath -ScriptArgs $sArgs -LogBox $logBox -StatusText $statusText -RunButton $runBtn -Strings $Strings
    }.GetNewClosure())

    $closeBtn.Add_Click({ $win.Close() }.GetNewClosure())

    if (-not $SkipAutoRun -and $ModalId -in @('audit', 'drift')) {
        $win.Add_ContentRendered({
            $sArgs = @(& $argBuilder '')
            Invoke-ModalScriptAsync -ScriptPath $scriptPath -ScriptArgs $sArgs -LogBox $logBox -StatusText $statusText -RunButton $runBtn -Strings $Strings
        }.GetNewClosure())
    }
    return $win
}

function Show-LiteModal {
    param(
        [Parameter(Mandatory = $true)][string]$ModalId,
        [System.Windows.Window]$Owner,
        [Parameter(Mandatory = $true)][pscustomobject]$Strings,
        [Parameter(Mandatory = $true)][hashtable]$Theme,
        [Parameter(Mandatory = $true)][string]$ToolkitDir
    )
    $win = Build-LiteModalWindow -ModalId $ModalId -Owner $Owner -Strings $Strings -Theme $Theme -ToolkitDir $ToolkitDir
    [void]$win.ShowDialog()
}
