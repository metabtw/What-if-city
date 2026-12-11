class_name CityPhrases
extends RefCounted

static func pick(turkish: bool, english: String, translated: String) -> String:
	return translated if turkish else english
