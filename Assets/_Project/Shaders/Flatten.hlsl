// Сплющивание базы в плоскость разреза (GDD §2): глубина мира z сжимается к _DF_CutZ.
// _DF_DepthSquash: 0 — 3D, 0.95 — 2D (глубина 1 → 0.05). Нормали не трогаем: свет остаётся как в 3D.
// Глобалы ставит WorldTransition. Вершинная функция графа SG_Palette.
#ifndef DF_FLATTEN_INCLUDED
#define DF_FLATTEN_INCLUDED

float _DF_CutZ;
float _DF_DepthSquash;

void Flatten_float(float3 PositionOS, out float3 Out)
{
    float3 world = TransformObjectToWorld(PositionOS);
    world.z = lerp(world.z, _DF_CutZ, _DF_DepthSquash);
    Out = TransformWorldToObject(world);
}

#endif
