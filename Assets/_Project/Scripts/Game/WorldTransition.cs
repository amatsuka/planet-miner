using System.Collections;
using UnityEngine;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Переход между мирами (GDD §2, §16): наезд на устье, поворот со сплющиванием базы в полосу,
    /// раскрытие шахты; наверх — те же фазы назад. Меняет только камеру, сплющивание и маску
    /// шахты: оба вида и симуляция живут всё время.
    /// </summary>
    public sealed class WorldTransition : MonoBehaviour
    {
        static readonly int CutZ = Shader.PropertyToID("_DF_CutZ");
        static readonly int DepthSquash = Shader.PropertyToID("_DF_DepthSquash");

        [SerializeField] Camera view;
        [SerializeField] Transform hills; // холмы MarsBase: сплющиваются и по высоте, иначе встают перед зданиями
        [SerializeField] Vector3 phases = new(0.3f, 0.6f, 0.5f); // вниз: наезд, поворот, раскрытие, с
        [SerializeField] float upDuration = 1.2f;  // наверх — те же фазы назад, пропорционально
        [SerializeField] float zoom = 1.6f;        // наезд на устье
        [SerializeField] float squash = 0.95f;     // глубина базы в 2D: 1 → 0.05
        [SerializeField] float skyline = 9.2f;     // верх кадра 2D над землёй: влезает ветряк (8.7 м)

        SurfaceView surface;
        MineView mine;
        Vector3 basePivot, mouth, hillsScale, hillsUp;
        float basePitch, baseYaw, baseSize, distance;

        public bool Underground { get; private set; }
        public bool Playing { get; private set; }

        public void Bind(SurfaceView surface, MineView mine, Vector3 mouth)
        {
            this.surface = surface;
            this.mine = mine;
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

        [ContextMenu("Вниз / Наверх")]
        public void Toggle()
        {
            if (!Playing) StartCoroutine(Play(!Underground));
        }

        IEnumerator Play(bool down)
        {
            Playing = true;
            float total = phases.x + phases.y + phases.z;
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
            float zoomIn = Ease(time / phases.x);
            float turn = Ease((time - phases.x) / phases.y);
            float open = Ease((time - phases.x - phases.y) / phases.z);

            float size = Mathf.Lerp(baseSize, baseSize / zoom, zoomIn);
            var rotation = Quaternion.Euler(Mathf.Lerp(basePitch, 0, turn), Mathf.Lerp(baseYaw, 360, turn), 0);
            var pivot = Vector3.Lerp(basePivot, mouth, zoomIn) + Vector3.up * ((skyline - size) * open);
            view.transform.SetPositionAndRotation(pivot - rotation * Vector3.forward * distance, rotation);
            view.orthographicSize = size;

            Shader.SetGlobalFloat(DepthSquash, squash * turn);
            hills.localScale = Vector3.Scale(hillsScale, Vector3.one - hillsUp * (squash * turn));
            surface.ToStrip(turn);
            mine.Open(open, 2 * size - skyline); // крышка уходит до низа кадра 2D
        }

        static float Ease(float t) => Mathf.SmoothStep(0, 1, t);

        void OnDisable() => Shader.SetGlobalFloat(DepthSquash, 0); // глобал переживает Play Mode
    }
}
