from kittens.tui.handler import result_handler
from kitty.fast_data_types import get_options, os_window_font_size


def main(args):
    return float(args[0]) if args else 16.5


@result_handler(no_ui=True)
def handle_result(args, result, target_window_id, boss):
    target = float(result)
    window = boss.window_id_map.get(target_window_id)
    if window is None:
        window = boss.window_for_dispatch or boss.active_window
    if window is None:
        return
    os_window_id = window.os_window_id
    current = os_window_font_size(os_window_id)
    new_size = get_options().font_size if abs(current - target) <= 0.25 else target
    boss.change_font_size(False, None, new_size)
