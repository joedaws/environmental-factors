%% @doc Identifiers and login tokens. A token is the only credential a player
%% has, so it comes from the cryptographic generator and only its hash is kept.
-module(ef_token).

-export([new_token/0, new_id/0, hash/1]).

-define(TOKEN_BYTES, 32).
-define(ID_BYTES, 9).

-spec new_token() -> binary().
new_token() -> encode(?TOKEN_BYTES).

-spec new_id() -> binary().
new_id() -> encode(?ID_BYTES).

-spec hash(binary()) -> binary().
hash(Token) -> crypto:hash(sha256, Token).

encode(Bytes) ->
    binary:encode_hex(crypto:strong_rand_bytes(Bytes)).
