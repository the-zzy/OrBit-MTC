param([string]$Payload, [switch]$Session)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
function Invoke-OrbitAction($request) {
$root = [Windows.Automation.AutomationElement]::FromHandle([IntPtr][long]$request.hwnd)
if ($root.Current.ProcessId -ne $request.pid -or $root.Current.Name -cne $request.title) {
    throw 'Test page changed'
}
$scope = [Windows.Automation.TreeScope]::Descendants
$any = [Windows.Automation.Condition]::TrueCondition
$nameProperty = [Windows.Automation.AutomationElement]::NameProperty
if ($request.mobileTab) {
    $tabType = New-Object Windows.Automation.PropertyCondition(
        [Windows.Automation.AutomationElement]::ControlTypeProperty, [Windows.Automation.ControlType]::TabItem)
    $tabs = @($root.FindAll($scope, $tabType) | Where-Object {
        $_.Current.ProcessId -eq $request.pid -and -not $_.Current.IsOffscreen -and
        $_.Current.Name -ceq $request.mobileTab
    })
    if ($tabs.Count -ne 1) { throw "Expected one visible mobile tab. Match count: $($tabs.Count)" }
    $selection = $tabs[0].GetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern)
    if ($request.action -eq 'open-tab') {
        if (-not $selection.Current.IsSelected) {
            if (-not $tabs[0].Current.IsEnabled) { throw 'Mobile tab is disabled' }
            $selection.Select()
        }
        for ($attempt = 0; $attempt -lt 20 -and -not $selection.Current.IsSelected; $attempt++) {
            Start-Sleep -Milliseconds 100
        }
    }
    if (-not $selection.Current.IsSelected) { throw 'Target mobile tab is not selected' }
    if ($request.action -eq 'open-tab') { return }
}
if ($request.action -eq 'inspect') { $elements = $root.FindAll($scope, $any) }
if ($request.action -in @('inspect', 'toolstrip')) {
    if (-not ('OrbitToolStrip' -as [type])) {
        Add-Type -Path (Join-Path $PSScriptRoot 'orbit_toolstrip.cs') -ReferencedAssemblies Accessibility
    }
    $toolbarCondition = New-Object Windows.Automation.PropertyCondition($nameProperty, 'toolStrip2')
    $toolbars = if ($request.toolbarHandles) {
        $request.toolbarHandles | ForEach-Object {
            [Windows.Automation.AutomationElement]::FromHandle([IntPtr][long]$_)
        }
    } else { $root.FindAll($scope, $toolbarCondition) }
    $toolbarItems = foreach ($element in $toolbars) {
        $current = $element.Current
        if ($current.ProcessId -eq $request.pid -and $current.Name -ceq 'toolStrip2' -and
            $current.NativeWindowHandle -and -not $current.IsOffscreen) {
            $rectangle = $current.BoundingRectangle
            if ($request.action -eq 'toolstrip' -and $rectangle.Height -le $rectangle.Width) { continue }
            [OrbitToolStrip]::Items($current.NativeWindowHandle)
        }
    }
    if ($request.action -eq 'inspect') {
        foreach ($item in $toolbarItems) {
            [pscustomobject]@{ name = $item.Name; type = 'ToolStripItem'; action = $item.Action; state = $item.State
                description = $item.Description; bounds = $item.Bounds } |
                ConvertTo-Json -Compress
        }
    } else {
        $buttons = @($toolbarItems | Where-Object {
            $bounds = $_.Bounds
            $_.Action -and -not ($_.State -band 0x18000) -and
                $bounds[3] -gt 0 -and $bounds[2] -lt 2 * $bounds[3]
        } |
            Sort-Object { $_.Bounds[1] })
        $slot = [int]$request.selector.slot
        if ($buttons.Count -ne [int]$request.selector.count -or $slot -lt 1 -or $slot -gt $buttons.Count) {
            throw "Toolbar layout changed: expected $($request.selector.count), found $($buttons.Count)"
        }
        $items = @($buttons[$slot - 1])
        if ($items.Count -ne 1 -or -not $items[0].Action -or ($items[0].State -band 0x18001)) {
            throw 'Expected one visible, enabled toolbar action'
        }
        if ($root.Current.Name -cne $request.title) { throw 'Test page changed' }
        $items[0].Invoke()
        return
    }
}
$selector = $request.selector
$anchor = $null
if ($selector.below) {
    $labelCondition = New-Object Windows.Automation.PropertyCondition($nameProperty, [string]$selector.below)
    $labelCandidates = if ($request.labelHandle) {
        [Windows.Automation.AutomationElement]::FromHandle([IntPtr][long]$request.labelHandle)
    } else { $root.FindAll($scope, $labelCondition) }
    $labels = @($labelCandidates | Where-Object {
        $_.Current.ProcessId -eq $request.pid -and
        -not $_.Current.IsOffscreen -and $_.Current.Name -ceq $selector.below -and
        $_.Current.ClassName -like 'WindowsForms*.STATIC.*'
    })
    if ($labels.Count -ne 1) { throw 'Expected one visible field label' }
    $anchor = $labels[0].Current.BoundingRectangle
}
if ($request.fieldHandles) {
    $elements = @($request.fieldHandles | ForEach-Object {
        [Windows.Automation.AutomationElement]::FromHandle([IntPtr][long]$_)
    })
} elseif ($request.action -ne 'inspect') {
    $condition = $any
    if ($selector.id) {
        $condition = New-Object Windows.Automation.PropertyCondition(
            [Windows.Automation.AutomationElement]::AutomationIdProperty, [string]$selector.id)
    } elseif ($selector.name) {
        $condition = New-Object Windows.Automation.PropertyCondition($nameProperty, [string]$selector.name)
    } elseif ($selector.type -match '^ControlType\.(\w+)$') {
        $field = [Windows.Automation.ControlType].GetField($Matches[1])
        if ($field) {
            $condition = New-Object Windows.Automation.PropertyCondition(
                [Windows.Automation.AutomationElement]::ControlTypeProperty, $field.GetValue($null))
        }
    }
    $elements = $root.FindAll($scope, $condition)
}
$matches = @()
foreach ($element in $elements) {
    $current = $element.Current
    if ($current.ProcessId -ne $request.pid -or $current.IsOffscreen) { continue }
    $type = $current.ControlType.ProgrammaticName
    if ($request.action -eq 'inspect') {
        $bounds = $current.BoundingRectangle
        $labelName = ''
        if ($current.LabeledBy) { $labelName = $current.LabeledBy.Current.Name }
        [pscustomobject]@{
            name = $current.Name; id = $current.AutomationId; type = $type
            class = $current.ClassName; enabled = $current.IsEnabled
            label = $labelName
            bounds = @($bounds.X, $bounds.Y, $bounds.Width, $bounds.Height)
            patterns = @($element.GetSupportedPatterns() | ForEach-Object { $_.ProgrammaticName })
        } |
            ConvertTo-Json -Compress
        continue
    }
    if ($anchor) {
        $bounds = $current.BoundingRectangle
        if ([Math]::Abs($bounds.Left - $anchor.Left) -gt 2 -or
            [Math]::Abs($bounds.Top - $anchor.Bottom) -gt 2) { continue }
    }
    if (($null -eq $selector.name -or $selector.name -ceq $current.Name) -and
        ($null -eq $selector.id -or $selector.id -ceq $current.AutomationId) -and
        ($null -eq $selector.type -or $selector.type -ceq $type)) {
        $matches += $element
    }
}
if ($request.action -eq 'inspect') { return }
if ($matches.Count -ne 1 -or
    ($request.action -notin @('read', 'assert-value', 'assert-saved') -and -not $matches[0].Current.IsEnabled)) {
    throw "Expected one visible, enabled control. Match count: $($matches.Count)"
}
if ($root.Current.Name -cne $request.title) { throw 'Test page changed' }
$control = $matches[0]
if ($selection -and -not $selection.Current.IsSelected) { throw 'Target mobile tab changed' }
switch ($request.action) {
    'native-query-button' {
        if ($control.Current.ControlType -ne [Windows.Automation.ControlType]::Button -or -not $control.Current.NativeWindowHandle) {
            throw 'Expected a native query button'
        }
        $control.Current.NativeWindowHandle
    }
    'native-edit' {
        if ($control.Current.ClassName -notlike 'WindowsForms*.EDIT.*' -or -not $control.Current.NativeWindowHandle) {
            throw 'Expected a native WinForms text box'
        }
        $control.Current.NativeWindowHandle
    }
    'native-button' {
        if ($control.Current.ClassName -notlike 'WindowsForms*.BUTTON.*' -or -not $control.Current.NativeWindowHandle) {
            throw 'Expected a native WinForms button'
        }
        $control.Current.NativeWindowHandle
    }
    'date' {
        $pattern = $control.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern)
        if (-not $request.value) {
            if ($pattern.Current.Value) { throw 'Date condition is not empty' }
            return
        }
        $target = [datetime]::ParseExact($request.value, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
        $pattern.SetValue([string]$request.value)
        if (([datetime]$pattern.Current.Value).Date -ne $target.Date) { throw 'Date readback differs' }
    }
    'query-results' {
        $condition = New-Object Windows.Automation.PropertyCondition(
            [Windows.Automation.AutomationElement]::ControlTypeProperty,
            [Windows.Automation.ControlType]::DataItem)
        $rows = @($control.FindAll($scope, $condition) | Where-Object {
            -not $_.Current.IsOffscreen -and -not $_.Current.BoundingRectangle.IsEmpty
        } | ForEach-Object { $_.Current.Name })
        ConvertTo-Json -InputObject @{visibleRowCount = $rows.Count; rowKeys = $rows} -Compress
    }
    'assert-saved' {
        if ($control.Current.IsEnabled) { throw 'Form is still editable after save' }
        $pattern = $control.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern)
        if ($pattern.Current.Value -cne $request.value) { throw 'Saved form value differs' }
    }
    'assert-value' {
        $pattern = $null
        $actual = $control.Current.Name
        if ($control.TryGetCurrentPattern([Windows.Automation.ValuePattern]::Pattern, [ref]$pattern)) {
            $actual = $pattern.Current.Value
        }
        if ($actual -cne $request.value) { throw "Unexpected control value: $actual" }
    }
    'read' {
        $pattern = $control.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern)
        ConvertTo-Json -InputObject $pattern.Current.Value -Compress
    }
    'invoke' {
        $pattern = $control.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern)
        $pattern.Invoke()
    }
    'value' {
        $pattern = $control.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern)
        if ($pattern.Current.IsReadOnly) { throw 'Input is read-only' }
        $pattern.SetValue([string]$request.value)
        if ($pattern.Current.Value -cne [string]$request.value) { throw 'Input readback differs' }
    }
    'toggle' {
        $pattern = $control.GetCurrentPattern([Windows.Automation.TogglePattern]::Pattern)
        $target = [Windows.Automation.ToggleState]::Off
        if ($request.value) { $target = [Windows.Automation.ToggleState]::On }
        for ($attempt = 0; $attempt -lt 2 -and $pattern.Current.ToggleState -ne $target; $attempt++) {
            $pattern.Toggle()
            Start-Sleep -Milliseconds 150
        }
        if ($pattern.Current.ToggleState -ne $target) { throw 'Checkbox readback differs' }
    }
    'select' {
        $expand = $control.GetCurrentPattern([Windows.Automation.ExpandCollapsePattern]::Pattern)
        $listItem = New-Object Windows.Automation.PropertyCondition(
            [Windows.Automation.AutomationElement]::ControlTypeProperty,
            [Windows.Automation.ControlType]::ListItem)
        $optionName = New-Object Windows.Automation.PropertyCondition($nameProperty, [string]$request.value)
        $exactOption = New-Object Windows.Automation.AndCondition($listItem, $optionName)
        $options = @($control.FindAll($scope, $exactOption) |
            Where-Object { $_.Current.IsEnabled -and $_.Current.Name -ceq $request.value })
        if ($options.Count -gt 1) { throw 'Expected one exact list option. Found duplicate options' }
        $opened = $expand.Current.ExpandCollapseState -eq [Windows.Automation.ExpandCollapseState]::Collapsed
        $openedHere = $false
        if ($opened -and $options.Count -eq 0) {
            $expand.Expand()
            $openedHere = $true
        }
        try {
            for ($attempt = 0; $attempt -lt 10 -and $options.Count -eq 0; $attempt++) {
                Start-Sleep -Milliseconds 100
                $options = @($control.FindAll($scope, $exactOption) |
                    Where-Object { $_.Current.IsEnabled -and $_.Current.Name -ceq $request.value })
            }
            if ($options.Count -ne 1) { throw "Expected one exact list option. Match count: $($options.Count)" }
            $item = $options[0].GetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern)
            if (-not $item.Current.IsSelected) {
                try { $item.Select() }
                catch {
                    if ($_.Exception.InnerException -isnot [NotSupportedException]) { throw }
                    $value = $control.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern)
                    $value.SetValue([string]$request.value)
                }
            }
            if (-not $item.Current.IsSelected) { throw 'List selection readback differs' }
        } finally {
            if ($openedHere -and $expand.Current.ExpandCollapseState -ne [Windows.Automation.ExpandCollapseState]::Collapsed) {
                $expand.Collapse()
            }
        }
    }
    default { throw 'Unknown action' }
}
}

function Convert-OrbitPayload([string]$encoded) {
    [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encoded)) | ConvertFrom-Json
}

if ($Session) {
    while ($null -ne ($line = [Console]::ReadLine())) {
        try {
            $output = @(Invoke-OrbitAction (Convert-OrbitPayload $line))
            $response = @{ ok = $true; output = $output -join "`n" }
        } catch {
            $response = @{ ok = $false; error = $_.Exception.Message }
        }
        [Console]::WriteLine(($response | ConvertTo-Json -Compress))
    }
} else {
    Invoke-OrbitAction (Convert-OrbitPayload $Payload)
}
