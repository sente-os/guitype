type error = [ `Storage of string ]

let error_to_string (`Storage message) = "the file system: " ^ message
let storage result = Result.map_error (fun message -> `Storage message) result

type folder = System.folder = Settings | Cache | Data | System_data | Home

let folder folder = storage (System.find_folder folder)
let installation () = storage (System.find_installation ())
let free_space = System.free_space
let trash path = storage (System.move_to_trash path)
let reveal path = storage (System.reveal path)
