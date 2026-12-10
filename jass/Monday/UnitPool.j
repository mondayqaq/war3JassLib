library UnitPoolLib requires IntListLib

// ============================================================================
// 增强版单位池（UnitPoolEx）
// 基于 IntList 的薄封装，提供单位类型专用的语义接口
// ============================================================================

// 创建一个空单位池并返回全局不重复的池ID
function UnitPoolExCreate takes nothing returns integer
    return IntListCreate()
endfunction

// 根据两个通用整数键获取固定单位池ID
// 同一 keyType 和 keyValue 组合在当前游戏中始终返回同一个全局不重复的池ID
function UnitPoolExGetKey takes integer keyType, integer keyValue returns integer
    return IntListGetKey(keyType, keyValue)
endfunction

// 销毁单位池
function UnitPoolExDestroy takes integer poolId returns nothing
    call IntListDestroy(poolId)
endfunction

// 添加单位类型到池中
// unique 为 true 时，若池中已存在相同 unitId 则跳过
function UnitPoolExAdd takes integer poolId, integer weight, integer unitId, boolean unique returns nothing
    call IntListAdd(poolId, weight, unitId, unique)
endfunction

// 从池中移除指定单位类型
function UnitPoolExRemove takes integer poolId, integer unitId returns nothing
    call IntListRemove(poolId, unitId)
endfunction

// 获取池中单位类型数量
function UnitPoolExGetSize takes integer poolId returns integer
    return IntListGetSize(poolId)
endfunction

// 获取池中指定索引的单位类型
// index 从1开始；池为空或索引无效时返回0
function UnitPoolExGetUnitCode takes integer poolId, integer index returns integer
    return IntListGetValue(poolId, index)
endfunction

// 打乱池中单位类型顺序
function UnitPoolExShuffle takes integer poolId returns nothing
    call IntListShuffle(poolId)
endfunction

// 更新指定单位类型的权重
// 若单位类型不存在于池中，则不做任何操作
function UnitPoolExSetWeight takes integer poolId, integer unitId, integer weight returns nothing
    call IntListSetWeight(poolId, unitId, weight)
endfunction

// 随机返回一个单位类型ID
// useWeight 为 true 时按权重随机，false 时等概率随机；池为空时返回0
function UnitPoolExGetRandomUnitCode takes integer poolId, boolean useWeight returns integer
    return IntListGetRandom(poolId, useWeight)
endfunction

// 随机创建单位
// useWeight 为 true 时按权重随机，false 时等概率随机；池为空时返回 null
function UnitPoolExPlaceUnit takes integer poolId, player owner, real x, real y, real facing, boolean useWeight returns unit
    local integer unitId = UnitPoolExGetRandomUnitCode(poolId, useWeight)

    if unitId == 0 then
        return null
    endif

    return CreateUnit(owner, unitId, x, y, facing)
endfunction

endlibrary
