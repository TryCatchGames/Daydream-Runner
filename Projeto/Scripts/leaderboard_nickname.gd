extends RefCounted

const LENGTH := 3
const CHARACTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"


static func filter(value: String) -> String:
	var result := ""
	for index in value.length():
		var code := value.unicode_at(index)
		if code >= 97 and code <= 122:
			code -= 32
		var character := String.chr(code)
		if character in CHARACTERS:
			result += character
	return result


static func is_valid(value: String) -> bool:
	return value.length() == LENGTH and filter(value).length() == LENGTH
