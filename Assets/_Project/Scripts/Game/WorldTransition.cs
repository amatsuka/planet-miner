using System.Collections;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Переход между мирами (GDD §2, §16): наезд на устье, поворот со сплющиванием базы в полосу,
    /// раскрытие шахты; наверх — те же фазы назад. Меняет только камеру, сплющивание и маску
    /// шахты: оба вида и симуляция живут всё время. В шахте камера идёт за аватаром по вертикали,
    /// выше кадра после раскрытия не поднимается.
    /// </summary>
    public sealed class WorldTransition : MonoBehaviour
    {
        static readonly int CutZ = Shader.PropertyToID("_DF_CutZ");
        static readonly int DepthSquash = Shader.PropertyToID("_DF_DepthSquash");

        [SerializeField] Camera view;
        [SerializeField] Transform location; // окружение MarsBase (земля, холмы, дороги): в 2D уменьшается вместе со зданиями
        [SerializeField] Transform hills; // холмы MarsBase: сплющиваются и по высоте, иначе встают перед зданиями
        [SerializeField] Vector3 phases = new(0.3f, 0.6f, 0.5f); // вниз: наезд, поворот, раскрытие, с
        [SerializeField] float upDuration = 1.2f;  // наверх — те же фазы назад, пропорционально
        [SerializeField] float zoom = 1.6f;        // наезд на устье
        [SerializeField] float squash = 0.95f;     // глубина базы в 2D: 1 → 0.05
        [SerializeField] float strip = 0.25f;      // доля кадра 2D над землёй — полоса базы

        SurfaceView surface;
        MineView mine;
        AvatarView avatar;
        Vector3 basePivot, mouth, hillsScale, hillsUp;
        float basePitch, baseYaw, baseSize, distance;

        public bool Underground { get; private set; }
        public bool Playing { get; private set; }

        /// <summary>Фазы по кривой: наезд и поворот, 0 — база, 1 — шахта.</summary>
        public float ZoomIn { get; private set; }
        public float Turn { get; private set; }

        float Total => phases.x + phases.y + phases.z;

        public void Bind(SurfaceView surface, MineView mine, AvatarView avatar, Vector3 mouth)
        {
            this.surface = surface;
            this.mine = mine;
            this.avatar = avatar;
            this.mouth = mouth;
            var cam = view.transform;
            basePitch = cam.eulerAngles.x;
            baseYaw = cam.eulerAngles.y;
            baseSize = view.orthographicSize;
            distance = cam.position.y / Mathf.Sin(basePitch * Mathf.Deg2Rad); // по лучу взгляда до земли
            basePivot = cam.position + cam.forward * distance;
            hillsScale = hills.localScale;
            var up = hills.InverseTransformDirection(Vector3.up);
            hillsUp = new Vector3(Mathf.Abs(up.x), Mathf.Abs(up.y), Mathf.Abs(up.z)); // ось высоты холмов в их осях
            Shader.SetGlobalFloat(CutZ, mouth.z);
            Apply(0);
        }

        /// <summary>Переход в мир аватара (GDD §2): идущий доигрывается, потом — в нужную сторону.</summary>
        public void Go(bool underground)
        {
            if (!Playing && underground != Underground) StartCoroutine(Play(underground));
        }

        void LateUpdate()
        {
            if (Underground && !Playing) Apply(Total); // за аватаром
        }

        IEnumerator Play(bool down)
        {
            Playing = true;
            float total = Total;
            float rate = down ? 1 : total / upDuration;
            for (float t = 0; t < total; t += Time.deltaTime * rate)
            {
                Apply(down ? t : total - t);
                yield return null;
            }
            Apply(down ? total : 0);
            Underground = down;
            Playing = false;
        }

        // Кадр перехода по шкале «вниз»: 0 — база, сумма фаз — шахта. Каждая фаза — ease-in-out;
        // поворот камеры, сплющивание и слоты — на одной кривой, иначе здания плывут от горизонта.
        void Apply(float time)
        {
            float zoomIn = ZoomIn = Ease(time / phases.x);
            float turn = Turn = Ease((time - phases.x) / phases.y);
            float open = Ease((time - phases.x - phases.y) / phases.z);

            float size = Mathf.Lerp(baseSize, baseSize / zoom, zoomIn);
            float skyline = 2 * size * strip; // верх кадра 2D над землёй
            var rotation = Quaternion.Euler(Mathf.Lerp(basePitch, 0, turn), Mathf.Lerp(baseYaw, 360, turn), 0);
            // Центр кадра 2D — на аватаре, но не выше, чем полоса базы в верхней четверти.
            float center = Mathf.Min(skyline - size, avatar.Center.y - mouth.y);
            var pivot = Vector3.Lerp(basePivot, mouth, zoomIn) + Vector3.up * (center * open);
            view.transform.SetPositionAndRotation(pivot - rotation * Vector3.forward * distance, rotation);
            view.orthographicSize = size;

            Shader.SetGlobalFloat(DepthSquash, squash * turn);
            hills.localScale = Vector3.Scale(hillsScale, Vector3.one - hillsUp * (squash * turn));
            // База уменьшается к устью, пока полоса не влезет в ширину кадра 2D: лифт остаётся над стволом,
            // линия земли на месте, шахта — в своём масштабе.
            // ponytail: вписываем только по ширине — при полной базе ветряк влезает в полосу до пропорций
            // ~2.2:1, ЦК под таймер HUD — до ~1.9:1; шире или неполная база (стройка, M3) — предел по высоте.
            float scale = Mathf.Lerp(1, Mathf.Min(1, size * view.aspect / surface.Reach), turn);
            Shrink(surface.transform, scale);
            Shrink(location, scale);
            surface.ToStrip(turn);
            mine.Open(open, 2 * size - skyline); // крышка уходит до низа кадра 2D
        }

        // Корни базы стоят в нуле: масштаб к устью — сдвиг на mouth · (1 − scale).
        void Shrink(Transform root, float scale)
        {
            root.localScale = Vector3.one * scale;
            root.position = mouth * (1 - scale);
        }

        static float Ease(float t) => Mathf.SmoothStep(0, 1, t);

        void OnDisable() => Shader.SetGlobalFloat(DepthSquash, 0); // глобал переживает Play Mode
    }
}
