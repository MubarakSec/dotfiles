from kittens.tui.handler import result_handler
from kitty.fast_data_types import get_options, global_font_size


def main(args):
    return float(args[0]) if args else 16.0


@result_handler(no_ui=True)
def handle_result(args, result, target_window_id, boss):
    target = float(result)
    # Toggle between the requested size and the configured default.
    if abs(global_font_size() - target) > 0.25:
        boss.set_font_size(target)
    else:
        boss.set_font_size(get_options().font_size)
