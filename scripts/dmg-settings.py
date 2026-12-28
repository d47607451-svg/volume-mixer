from pathlib import Path
root = Path(defines['project_root'])
format = 'UDZO'
filesystem = 'HFS+'
files = [str(root / 'dist' / 'Volume Mixer.app')]
symlinks = {'Applications': '/Applications'}
icon_locations = {'Volume Mixer.app': (150, 151), 'Applications': (390, 151)}
background = str(root / 'assets' / 'installer-background.png')
window_rect = ((160, 160), (540, 300))
icon_size = 92
text_size = 13
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
arrange_by = None
badge_icon = str(root / 'assets' / 'AppIcon.icns')
