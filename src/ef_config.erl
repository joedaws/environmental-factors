%% @doc Settings from sys.config, with the defaults used when one is absent.
-module(ef_config).

-export([get/1]).

-spec get(atom()) -> term().
get(Key) -> application:get_env(environmental_factors, Key, default(Key)).

default(listen_ip) -> {127, 0, 0, 1};
default(listen_port) -> 8081;
default(listen_socket) -> "";
default(site_origin) -> "";
default(data_dir) -> "data";
default(map_size) -> {5, 5};
default(cells_per_region) -> 3;
default(sight) -> 5;
default(match_rounds) -> 8;
default(encounter_chance) -> 0.12;
default(steps_between_drifts) -> 20;
default(turn_timeout_ms) -> 90000;
default(bot_delay_ms) -> 1600;
default(lesson_idle_ms) -> 1800000;
default(wander_interval_ms) -> 8000;
default(save_delay_ms) -> 2000.
