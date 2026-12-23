%% @doc The game's catalog: dimensions, cards, archetypes, places, characters.
%%
%% Loaded once from priv/content at startup and kept in persistent_term, so
%% every process can read it without copying.
-module(ef_content).

-export([load/0, dimensions/0, dimension/1, find_dimension/1, find_state/2]).
-export([cards/0, card/1, find_card/1, cards_for/1]).
-export([archetypes/0, archetype/1, find_archetype/1]).
-export([places/0, wanderers/0, encounters/0]).
-export([read/1]).

-export_type([dimension/0, card/0, effect/0, condition/0, action/0, move/0,
              archetype/0, character/0]).

-type dimension() ::
    #{id := atom(), kind := continuum, label := binary(),
      positive := binary(), negative := binary()}
  | #{id := atom(), kind := discrete, label := binary(),
      states := [{atom(), binary()}]}.
-type move() :: integer() | {either, pos_integer()} | atom().
-type condition() :: always
                   | {atom(), at_least | at_most, integer()}
                   | {atom(), is, atom()}.
-type action() :: play_again | {atom(), integer() | atom()}.
-type effect() :: {condition(), action()}.
-type card() :: #{id := binary(), name := binary(), dimension := atom(),
                  move := move(), effects := [effect()]}.
-type archetype() :: #{id := atom(), name := binary(), tagline := binary(),
                       needs := ef_point:point(), origin := binary(),
                       motivation := binary()}.
-type character() :: #{name := binary(), look := atom(), archetype := atom(), greeting := binary()}.

-define(KEY(Name), {?MODULE, Name}).

-spec load() -> ok.
load() ->
    Dimensions = [dimension_from_term(T) || T <- read("dimensions.config")],
    Cards = [card_from_term(T) || T <- read("cards.config")],
    Archetypes = [archetype_from_term(T) || T <- read("archetypes.config")],
    Neighbors = read("neighbors.config"),
    Catalog = #{
        dimensions => Dimensions,
        cards => Cards,
        archetypes => Archetypes,
        places => [text(Name) || {place, Name} <- read("places.config")],
        wanderers => [character(N) || N <- Neighbors, element(1, N) =:= wanderer],
        encounters => [character(N) || N <- Neighbors, element(1, N) =:= encounter]
    },
    ok = ef_content_check:check(Catalog),
    maps:foreach(fun(Name, Value) -> persistent_term:put(?KEY(Name), Value) end, Catalog),
    persistent_term:put(?KEY(dimension_index), index(Dimensions)),
    persistent_term:put(?KEY(card_index), index(Cards)),
    persistent_term:put(?KEY(archetype_index), index(Archetypes)).

-spec dimensions() -> [dimension()].
dimensions() -> persistent_term:get(?KEY(dimensions)).

-spec dimension(atom()) -> dimension().
dimension(Id) -> maps:get(atom_to_binary(Id), persistent_term:get(?KEY(dimension_index))).

%% @doc Looks a dimension up by its external name without creating atoms.
-spec find_dimension(binary()) -> {ok, dimension()} | error.
find_dimension(Name) -> maps:find(Name, persistent_term:get(?KEY(dimension_index))).

-spec find_state(dimension(), binary()) -> {ok, atom()} | error.
find_state(#{kind := discrete, states := States}, Name) ->
    case [State || {State, _} <- States, atom_to_binary(State) =:= Name] of
        [State] -> {ok, State};
        [] -> error
    end.

-spec cards() -> [card()].
cards() -> persistent_term:get(?KEY(cards)).

-spec card(binary()) -> card().
card(Id) -> maps:get(Id, persistent_term:get(?KEY(card_index))).

-spec find_card(binary()) -> {ok, card()} | error.
find_card(Id) -> maps:find(Id, persistent_term:get(?KEY(card_index))).

-spec cards_for(atom()) -> [card()].
cards_for(Dimension) -> [C || #{dimension := D} = C <- cards(), D =:= Dimension].

-spec archetypes() -> [archetype()].
archetypes() -> persistent_term:get(?KEY(archetypes)).

-spec archetype(atom()) -> archetype().
archetype(Id) -> maps:get(atom_to_binary(Id), persistent_term:get(?KEY(archetype_index))).

-spec find_archetype(binary()) -> {ok, archetype()} | error.
find_archetype(Name) -> maps:find(Name, persistent_term:get(?KEY(archetype_index))).

-spec places() -> [binary()].
places() -> persistent_term:get(?KEY(places)).

-spec wanderers() -> [character()].
wanderers() -> persistent_term:get(?KEY(wanderers)).

-spec encounters() -> [character()].
encounters() -> persistent_term:get(?KEY(encounters)).

%% @doc The terms in one of the files in priv/content.
-spec read(file:filename()) -> [term()].
read(File) ->
    Path = filename:join([code:priv_dir(environmental_factors), "content", File]),
    case file:consult(Path) of
        {ok, Terms} -> Terms;
        {error, Reason} -> error({unreadable_content, Path, file:format_error(Reason)})
    end.

%% Internal

dimension_from_term({continuum, Id, Label, Positive, Negative}) ->
    #{id => Id, kind => continuum, label => text(Label),
      positive => text(Positive), negative => text(Negative)};
dimension_from_term({discrete, Id, Label, States}) ->
    #{id => Id, kind => discrete, label => text(Label),
      states => [{State, text(StateLabel)} || {State, StateLabel} <- States]}.

card_from_term({card, Name, Dimension, Move, Effects}) ->
    #{id => slug(Name), name => text(Name), dimension => Dimension,
      move => Move, effects => Effects}.

archetype_from_term({archetype, Id, Name, Tagline, Needs, Origin, Motivation}) ->
    #{id => Id, name => text(Name), tagline => text(Tagline), needs => maps:from_list(Needs),
      origin => text(Origin), motivation => text(Motivation)}.

character({_Kind, Name, Look, Archetype, Greeting}) ->
    #{name => text(Name), look => Look, archetype => Archetype, greeting => text(Greeting)}.

index(Entries) ->
    maps:from_list([{index_key(Id), Entry} || #{id := Id} = Entry <- Entries]).

index_key(Id) when is_atom(Id) -> atom_to_binary(Id);
index_key(Id) when is_binary(Id) -> Id.

text(String) -> unicode:characters_to_binary(String).

slug(Name) ->
    Lower = string:lowercase(text(Name)),
    Dashed = re:replace(Lower, "[^a-z0-9]+", "-", [global, {return, binary}]),
    string:trim(Dashed, both, "-").
