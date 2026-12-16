type error = [ `Storage of string ]

let error_to_string (`Storage message) = "the file system: " ^ message
let storage result = Result.map_error (fun message -> `Storage message) result

type folder = System.folder = Settings | Cache | Data | System_data | Home

let folder = System.find_folder
let free_space = System.free_space
let trash path = storage (System.move_to_trash path)
let reveal path = storage (System.reveal path)
