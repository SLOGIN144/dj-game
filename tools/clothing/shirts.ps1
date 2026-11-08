# Draws the club's own classic shirts for the guests (docs/superpowers/specs/2026-11-08-living-guests-design.md):
# one 585 x 559 PNG per design in art/clothing, on Roblox's classic shirt template, plus a preview of every front
# in art/review/_guest_shirts.png. Transparent areas show the guest's skin, so short sleeves leave the forearms
# bare. Run from the repo root:  powershell -ExecutionPolicy Bypass -File tools/clothing/shirts.ps1
#
# Template regions (docs: create.roblox.com/docs/avatar/classic-clothing; the coordinates are the standard 585 x 559
# template's): torso faces are 128 x 128 (front, back), 64 x 128 (sides) and 128 x 64 (up, down); arm faces are
# 64 x 128 (four sides) and 64 x 64 (up, down).

Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$outDir = Join-Path $root "art/clothing"
New-Item -ItemType Directory -Force $outDir | Out-Null

$torso = @{
	front = @(231, 74, 128, 128); back = @(427, 74, 128, 128)
	right = @(165, 74, 64, 128); left = @(361, 74, 64, 128)
	up = @(231, 8, 128, 64); down = @(231, 204, 128, 64)
}
# Each arm: its four 64 x 128 sides (shoulder at the top), its top and its bottom.
$arms = @(
	@{ sides = @(@(19, 355), @(85, 355), @(151, 355), @(217, 355)); up = @(217, 289); down = @(217, 485) },
	@{ sides = @(@(308, 355), @(374, 355), @(440, 355), @(506, 355)); up = @(308, 289); down = @(308, 485) }
)

function Colour([string]$hex) { [System.Drawing.ColorTranslator]::FromHtml($hex) }
function Fill($g, $colour, $x, $y, $w, $h) {
	$brush = New-Object System.Drawing.SolidBrush $colour
	$g.FillRectangle($brush, $x, $y, $w, $h)
	$brush.Dispose()
}
function FillFace($g, $colour, $face) { Fill $g $colour $face[0] $face[1] $face[2] $face[3] }

# The body and sleeves of a design. $sleeve: 0 = none (tank top), 48 = short, 128 = long.
function Base($g, $body, $sleeveColour, $sleeve) {
	foreach ($face in $torso.Values) { FillFace $g $body $face }
	if ($sleeve -le 0) { return }
	foreach ($arm in $arms) {
		Fill $g $sleeveColour $arm.up[0] $arm.up[1] 64 64
		foreach ($side in $arm.sides) { Fill $g $sleeveColour $side[0] $side[1] 64 $sleeve }
		if ($sleeve -ge 128) { Fill $g $sleeveColour $arm.down[0] $arm.down[1] 64 64 }
	}
}
# Horizontal stripes round the torso (front, sides, back) between y0 and y1 of the 128 tall faces.
function Bands($g, $colour, $y0, $height, $every, $count) {
	foreach ($name in @("front", "back", "right", "left")) {
		$face = $torso[$name]
		for ($i = 0; $i -lt $count; $i++) {
			Fill $g $colour $face[0] ($face[1] + $y0 + $i * $every) $face[2] $height
		}
	}
}
function Words($g, $text, $colour, $size, $y) {
	$font = New-Object System.Drawing.Font("Arial Black", $size, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
	$brush = New-Object System.Drawing.SolidBrush $colour
	$format = New-Object System.Drawing.StringFormat
	$format.Alignment = [System.Drawing.StringAlignment]::Center
	$face = $torso.front
	$rect = New-Object System.Drawing.RectangleF($face[0], ($face[1] + $y), $face[2], ($size * 1.6))
	$g.DrawString($text, $font, $brush, $rect, $format)
	$font.Dispose(); $brush.Dispose()
}
# A check pattern over every coloured face (flannel).
function Plaid($g, $line, $every) {
	$faces = @($torso.Values)
	foreach ($arm in $arms) {
		$faces += , @($arm.up[0], $arm.up[1], 64, 64)
		foreach ($side in $arm.sides) { $faces += , @($side[0], $side[1], 64, 128) }
		$faces += , @($arm.down[0], $arm.down[1], 64, 64)
	}
	foreach ($face in $faces) {
		for ($o = 4; $o -lt $face[2]; $o += $every) { Fill $g $line ($face[0] + $o) $face[1] 6 $face[3] }
		for ($o = 4; $o -lt $face[3]; $o += $every) { Fill $g $line $face[0] ($face[1] + $o) $face[2] 6 }
	}
}

$designs = [ordered]@{
	club_coral_tee     = {
		param($g)
		Base $g (Colour "#F27A64") (Colour "#F27A64") 48
		Bands $g (Colour "#FFF4E8") 44 10 0 1
	}
	club_mustard_hoodie = {
		param($g)
		Base $g (Colour "#E2A93B") (Colour "#E2A93B") 128
		$f = $torso.front
		Fill $g (Colour "#C68E26") ($f[0] + 24) ($f[1] + 78) 80 36
		Fill $g (Colour "#FFFFFF") ($f[0] + 48) ($f[1]) 4 34
		Fill $g (Colour "#FFFFFF") ($f[0] + 76) ($f[1]) 4 34
	}
	club_lilac_vibes   = {
		param($g)
		Base $g (Colour "#B79CED") (Colour "#B79CED") 48
		Words $g "VIBES" (Colour "#FFFFFF") 26 40
	}
	club_black_neon    = {
		param($g)
		Base $g (Colour "#1C1B26") (Colour "#1C1B26") 48
		Bands $g (Colour "#33E6F0") 40 12 0 1
		Bands $g (Colour "#FF4FB4") 58 12 0 1
	}
	club_raglan        = {
		param($g)
		Base $g (Colour "#F4F4F0") (Colour "#2A3A6E") 128
		Words $g "BASS" (Colour "#2A3A6E") 30 40
	}
	club_red_flannel   = {
		param($g)
		Base $g (Colour "#B8322E") (Colour "#B8322E") 128
		Plaid $g (Colour "#3A1214") 22
	}
	club_breton        = {
		param($g)
		Base $g (Colour "#FAFAF6") (Colour "#FAFAF6") 48
		Bands $g (Colour "#23305E") 8 8 18 7
	}
	club_yellow_tank   = {
		param($g)
		Base $g (Colour "#F5D547") (Colour "#F5D547") 0
		Bands $g (Colour "#E86A2E") 100 8 0 1
	}
	club_purple_bomber = {
		param($g)
		Base $g (Colour "#5B2D8E") (Colour "#5B2D8E") 128
		$f = $torso.front
		Fill $g (Colour "#F28C28") ($f[0] + 62) $f[1] 4 128
		Fill $g (Colour "#F28C28") $f[0] $f[1] 128 8
		Bands $g (Colour "#F28C28") 120 8 0 1
	}
}

$previewWidth = 140 * $designs.Count
$preview = New-Object System.Drawing.Bitmap $previewWidth, 160
$pg = [System.Drawing.Graphics]::FromImage($preview)
$pg.Clear((Colour "#2B2A36"))
$index = 0
foreach ($name in $designs.Keys) {
	$bitmap = New-Object System.Drawing.Bitmap 585, 559, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
	$g = [System.Drawing.Graphics]::FromImage($bitmap)
	$g.Clear([System.Drawing.Color]::Transparent)
	$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAlias
	& $designs[$name] $g
	$g.Dispose()
	$path = Join-Path $outDir "$name.png"
	$bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
	# The front of the torso in the preview, with its name.
	$f = $torso.front
	$src = New-Object System.Drawing.Rectangle($f[0], $f[1], $f[2], $f[3])
	$dst = New-Object System.Drawing.Rectangle((6 + 140 * $index), 6, 128, 128)
	$pg.DrawImage($bitmap, $dst, $src, [System.Drawing.GraphicsUnit]::Pixel)
	$font = New-Object System.Drawing.Font("Arial", 9)
	$pg.DrawString($name.Replace("club_", ""), $font, [System.Drawing.Brushes]::White, (6 + 140 * $index), 140)
	$font.Dispose()
	$bitmap.Dispose()
	Write-Output "wrote $path"
	$index++
}
$pg.Dispose()
$previewPath = Join-Path $root "art/review/_guest_shirts.png"
$preview.Save($previewPath, [System.Drawing.Imaging.ImageFormat]::Png)
$preview.Dispose()
Write-Output "wrote $previewPath"
