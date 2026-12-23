%% @doc How people in the world meet: random encounters, wanderers, invitations
%% between players, and what a finished match does to the place it was held.
-module(ef_meetings).

-export([answer_encounter/3, approach/4, invite/4, answer_invite/4, drop_invites/2]).
-export([finish/3, abandon/2, participant/1]).

-export_type([match_entry/0, invite/0, started/0]).

-type mode() :: contest | cooperate.
-type match_entry() :: #{id := binary(), position := ef_world:position(), mode := mode(),
                         players := [binary()], npcs := [binary()]}.
-type invite() :: #{id := binary(), from := binary(), to := binary(), mode := mode()}.
%% A match that now has to be run: its bookkeeping and its opening state.
-type started() :: {match, ef_world:world(), match_entry(), ef_match:match()}.
-type problem() :: busy | region_busy | nobody_there | no_encounter | no_invite.

%% @doc Replies to a random encounter: contest it, work with it, or walk on.
-spec answer_encounter(ef_world:world(), binary(), mode() | walk_on) ->
    {ok, ef_world:world()} | started() | {error, problem()}.
answer_encounter(#{npcs := Npcs} = World, PlayerId, Answer) ->
    case ef_world:player(World, PlayerId) of
        #{encounter := none} -> {error, no_encounter};
        #{encounter := NpcId} ->
            Free = ef_world:update_player(World, PlayerId, fun(P) -> P#{encounter := none} end),
            respond(Free, PlayerId, maps:get(NpcId, Npcs), Answer)
    end.

%% @doc Starts a match with a wanderer who is within reach.
-spec approach(ef_world:world(), binary(), binary(), mode()) -> started() | {error, problem()}.
approach(#{npcs := Npcs} = World, PlayerId, NpcId, Mode) ->
    #{position := Cell} = Player = ef_world:player(World, PlayerId),
    case {ef_player:is_free(Player), Npcs} of
        {false, _} -> {error, busy};
        {true, #{NpcId := #{cell := At, kind := wanderer, match := none} = Npc}} ->
            case ef_world:is_within_reach(World, Cell, At) of
                true -> start(World, Mode, Player, Npc);
                false -> {error, nobody_there}
            end;
        _ -> {error, nobody_there}
    end.

%% @doc Invites another player who is within reach. A new invitation replaces
%% any earlier one from the same player.
-spec invite(ef_world:world(), binary(), binary(), mode()) ->
    {ok, ef_world:world()} | {error, problem()}.
invite(World, FromId, ToId, Mode) ->
    case can_meet(World, FromId, ToId) of
        ok ->
            #{invites := Invites} = World,
            Others = maps:filter(fun(_, #{from := From}) -> From =/= FromId end, Invites),
            Id = ef_token:new_id(),
            {ok, World#{invites := Others#{Id => #{id => Id, from => FromId, to => ToId,
                                                   mode => Mode}}}};
        {error, _} = Error -> Error
    end.

-spec answer_invite(ef_world:world(), binary(), binary(), accept | decline) ->
    {ok, ef_world:world()} | started() | {error, problem()}.
answer_invite(#{invites := Invites} = World, PlayerId, InviteId, Answer) ->
    case Invites of
        #{InviteId := #{to := PlayerId} = Invite} ->
            answer(World#{invites := maps:remove(InviteId, Invites)}, Invite, Answer);
        _ -> {error, no_invite}
    end.

%% @doc Withdraws invitations to and from somebody who has moved on.
-spec drop_invites(ef_world:world(), binary()) -> ef_world:world().
drop_invites(#{invites := Invites} = World, PlayerId) ->
    World#{invites := maps:filter(
        fun(_, #{from := From, to := To}) -> From =/= PlayerId andalso To =/= PlayerId end,
        Invites)}.

%% @doc Applies a finished match. The region keeps the environment the match
%% left behind, then moves one more step toward whatever the winners need.
-spec finish(ef_world:world(), binary(), ef_match:match()) -> ef_world:world().
finish(#{matches := Matches, regions := Regions} = World, MatchId, Match) ->
    #{position := Position, players := Players} = Entry = maps:get(MatchId, Matches),
    #{name := Place} = Region = maps:get(Position, Regions),
    Reshaped = World#{regions := Regions#{Position := Region#{env := aftermath(Match)}}},
    Released = release(Reshaped, Entry),
    Recorded = lists:foldl(fun(Id, W) -> record(W, Id, Match, Place) end, Released, Players),
    Settled = lists:foldl(fun(Id, W) -> ef_world:settle(W, Id) end, Recorded, Players),
    ef_world:announce(Settled, headline(Match, Place)).

%% @doc Frees everybody from a match that ended without a result.
-spec abandon(ef_world:world(), binary()) -> ef_world:world().
abandon(#{matches := Matches} = World, MatchId) ->
    release(World, maps:get(MatchId, Matches)).

%% @doc What a match needs to know about a player or a neighbor.
-spec participant(ef_player:player() | ef_world:npc()) -> ef_match_setup:participant().
participant(#{token_hash := _} = Player) ->
    #{archetype := Archetype} = Player,
    (maps:with([id, name, archetype, home], Player))#{kind => player, look => Archetype};
participant(#{greeting := _} = Npc) ->
    (maps:with([id, name, look, archetype, home], Npc))#{kind => npc}.

%% Internal: starting

respond(World, _PlayerId, #{id := NpcId}, walk_on) -> {ok, ef_world:take_npc(World, NpcId)};
respond(World, PlayerId, Npc, Mode) -> start(World, Mode, ef_world:player(World, PlayerId), Npc).

answer(World, _Invite, decline) -> {ok, World};
answer(World, #{from := FromId, to := ToId, mode := Mode}, accept) ->
    case can_meet(World, FromId, ToId) of
        ok -> start(World, Mode, ef_world:player(World, FromId), ef_world:player(World, ToId));
        {error, _} = Error -> Error
    end.

can_meet(#{players := Players} = World, FromId, ToId) when FromId =/= ToId ->
    #{position := Cell} = From = ef_world:player(World, FromId),
    case Players of
        #{ToId := #{position := At, is_online := true} = To} ->
            IsReachable = ef_world:is_within_reach(World, Cell, At),
            AreFree = ef_player:is_free(From) andalso ef_player:is_free(To),
            can_meet_now(IsReachable, AreFree);
        _ -> {error, nobody_there}
    end;
can_meet(_World, _Same, _Same2) -> {error, nobody_there}.

can_meet_now(false, _AreFree) -> {error, nobody_there};
can_meet_now(true, false) -> {error, busy};
can_meet_now(true, true) -> ok.

%% The match takes place in the region where the first player is standing.
start(World, Mode, #{position := Cell} = Player, Other) ->
    Position = ef_world:position_of(World, Cell),
    case ef_world:is_busy(World, Position) of
        true -> {error, region_busy};
        false ->
            #{env := Env} = ef_world:region_at(World, Position),
            Match = ef_match_setup:Mode(participant(Player), participant(Other), Env),
            open(World, Mode, Position, [Player, Other], Match)
    end.

open(#{matches := Matches} = World, Mode, Position, People, Match) ->
    MatchId = ef_token:new_id(),
    PlayerIds = [Id || #{id := Id, token_hash := _} <- People],
    Npcs = [N || #{greeting := _} = N <- People],
    Entry = #{id => MatchId, position => Position, mode => Mode, players => PlayerIds,
              npcs => [Id || #{id := Id} <- Npcs]},
    Seated = lists:foldl(fun(Id, W) -> join(W, Id, MatchId) end, World, PlayerIds),
    Occupied = lists:foldl(fun(N, W) -> ef_world:put_npc(W, N#{match := MatchId}) end, Seated, Npcs),
    {match, Occupied#{matches := Matches#{MatchId => Entry}}, Entry, Match}.

join(World, PlayerId, MatchId) ->
    ef_world:update_player(drop_invites(World, PlayerId), PlayerId,
                           fun(P) -> P#{match := MatchId} end).

%% Internal: finishing

aftermath(#{env := Env, sides := Sides, outcome := #{winner := Winner}}) ->
    #{point := Point} = lists:nth(Winner, Sides),
    ef_point:nudge(Env, Point);
aftermath(#{env := Env}) -> Env.

release(#{matches := Matches} = World, #{id := MatchId, players := Players, npcs := NpcIds}) ->
    Closed = World#{matches := maps:remove(MatchId, Matches)},
    Freed = lists:foldl(
        fun(Id, W) -> ef_world:update_player(W, Id, fun(P) -> P#{match := none} end) end,
        Closed, Players),
    lists:foldl(fun release_npc/2, Freed, NpcIds).

release_npc(NpcId, #{npcs := Npcs} = World) ->
    case maps:get(NpcId, Npcs) of
        #{kind := encounter} -> ef_world:take_npc(World, NpcId);
        Wanderer -> ef_world:put_npc(World, Wanderer#{match := none})
    end.

record(World, PlayerId, #{mode := Mode, outcome := Outcome} = Match, Place) ->
    IsWinner = maps:get(winner, Outcome, none) =:= ef_match:side_of(Match, PlayerId),
    ef_world:update_player(World, PlayerId, fun(P) ->
        note_result(P, Mode, Outcome, IsWinner, Place)
    end).

note_result(Player, _Mode, #{reason := balanced}, _IsWinner, Place) ->
    ef_player:note(Player, ["Nobody won at ", Place, ". It settled somewhere in between."]);
note_result(Player, contest, _Outcome, true, Place) ->
    ef_player:note(ef_player:count(Player, wins), ["You won at ", Place, ". It suits you better now."]);
note_result(Player, contest, _Outcome, false, Place) ->
    ef_player:note(ef_player:count(Player, losses), ["You lost at ", Place, ". It has changed."]);
note_result(Player, cooperate, _Outcome, true, Place) ->
    ef_player:note(ef_player:count(Player, harmonies), ["Together, you brought ", Place, " into harmony."]);
note_result(Player, cooperate, _Outcome, false, Place) ->
    ef_player:note(ef_player:count(Player, losses), [Place, " unravelled in spite of you both."]).

headline(#{sides := Sides, outcome := #{winner := Winner}}, Place) ->
    #{name := Name} = lists:nth(Winner, Sides),
    [Place, " has shifted toward ", Name, "."];
headline(_Match, Place) -> [Place, " has found an uneasy balance."].
