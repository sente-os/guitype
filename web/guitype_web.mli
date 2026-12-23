(** What a program asks of the web, over Spindle's HTTP client.

    A library of its own, so that a program that asks nothing of the web carries
    no HTTPS. *)

type t

val create :
  sw:Eio.Switch.t ->
  net:_ Eio.Net.t ->
  mono_clock:_ Eio.Time.Mono.t ->
  about:Guitype.App.about ->
  t
(** The web for as long as [sw] lasts: made once, as the program starts, for all
    it asks, so that its connections are kept between requests. Servers are told
    the name and the version in [about]. *)

val client : t -> Spindle_client.t
(** The client itself, for what {!download} is not: an answer read into memory,
    a stream, a WebSocket. It trusts the authorities the system does. *)

val request : string -> string * (string * string) list
(** An address as {!client} takes it, and the headers it asks for: a person or a
    playlist writes spaces, letters beyond ASCII and [user:password@], which a
    browser escapes or sends apart, and so does this. It asks for any kind of
    answer, as some servers soon refuse who does not say. {!download} does it
    itself. *)

type error = [ `Download of string ]

val error_to_string : error -> string
(** The error, in a sentence. *)

(** How a download ended that did not fail: the file was written, or the server
    has no such file. *)
type outcome = Fetched | Not_found

val download :
  t ->
  ?timeout:Mtime.Span.t ->
  ?on_progress:(int -> unit) ->
  url:string ->
  string ->
  (outcome, [> error ]) result
(** [download t ~url path] fetches [url] into the file [path], following
    redirections; the file is written whole or not at all. A server's 404 or 410
    is [Not_found]. It gives up after [timeout], 30 seconds unless given, in
    all, or once a server says nothing for 30 seconds. A server that could not
    be found or reached is tried three times, and one too busy that says in how
    many seconds to ask again is asked again then; one that gives a date is not.
    Cancelling the fiber stops it. [on_progress] hears the bytes fetched so far,
    every half second. *)
