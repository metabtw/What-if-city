class_name PlatformBridge
extends RefCounted

const PRODUCT := "whatif_city_premium"
const SINGLETON := "WhatIfNative"

static func native() -> Object:
	return Engine.get_singleton(SINGLETON) if Engine.has_singleton(SINGLETON) else null

static func premium() -> bool:
	var service: Object = native()
	return service != null and service.has_method("has_verified_entitlement") and bool(service.call("has_verified_entitlement", PRODUCT))

static func supports(method: StringName) -> bool:
	var service: Object = native()
	return service != null and service.has_method(method)

static func purchase(restore: bool) -> void:
	var method := &"restore_purchases" if restore else &"purchase"
	if supports(method):
		native().call(method, PRODUCT)
