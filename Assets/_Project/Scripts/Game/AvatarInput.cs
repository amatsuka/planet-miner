using DeepFrontier.Core;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem;

namespace DeepFrontier.Game
{
    /// <summary>
    /// Ввод аватара (GDD §8): держит левую кнопку мыши или палец — курсор, к которому идти; без них
    /// клавиатура ставит виртуальный курсор от аватара — WASD, пробел как W. Точка экрана переводится
    /// в координаты мира, где аватар: на базе — точка на земле (x, z), в шахте и клети — на плоскости разреза.
    /// Нажатие, начатое над интерфейсом (меню стройки), аватара не ведёт до отпускания.
    /// </summary>
    public sealed class AvatarInput
    {
        const float KeyReach = 0.1f; // виртуальный курсор клавиатуры: столько высоты экрана на клавишу

        readonly Camera view;
        readonly GameState state;
        readonly MineView mine;
        readonly AvatarView avatar;
        bool pressed, overUi; // указатель нажат с прошлого чтения; нажатие началось над интерфейсом

        public AvatarInput(Camera view, GameState state, MineView mine, AvatarView avatar)
        {
            this.view = view;
            this.state = state;
            this.mine = mine;
            this.avatar = avatar;
        }

        public AvatarIntent Read()
        {
            bool surface = state.avatar.place == Place.Surface;
            Vector2 screen;
            var pointer = Pointer.current; // мышь и касание — один указатель
            bool press = pointer != null && pointer.press.isPressed;
            if (press && !pressed) overUi = EventSystem.current != null && EventSystem.current.IsPointerOverGameObject();
            pressed = press;
            if (press && !overUi) screen = pointer.position.ReadValue();
            else if (Keys() is var keys && keys != Vector2.zero)
                // На базе курсор — от ног, иначе клавиша вбок уводит по диагонали; в шахте — от центра, как Aim.
                screen = (Vector2)view.WorldToScreenPoint(surface ? avatar.transform.position : avatar.Center)
                         + keys * (Screen.height * KeyReach);
            else return default;

            var ray = view.ScreenPointToRay(screen);
            if (surface)
            {
                var ground = ray.GetPoint(-ray.origin.y / ray.direction.y);
                return new AvatarIntent { held = true, target = new Vector2(ground.x, ground.z) };
            }
            float cut = mine.transform.position.z;
            return new AvatarIntent { held = true, target = mine.ToMine(ray.GetPoint((cut - ray.origin.z) / ray.direction.z)) };
        }

        // Вверх — вдвое дальше, чем вбок: с клавишей вбок курсор всё равно круче угла прыжка.
        static Vector2 Keys()
        {
            var k = Keyboard.current;
            if (k == null) return Vector2.zero;
            int x = (k.dKey.isPressed ? 1 : 0) - (k.aKey.isPressed ? 1 : 0);
            int y = (k.wKey.isPressed || k.spaceKey.isPressed ? 1 : 0) - (k.sKey.isPressed ? 1 : 0);
            return new Vector2(x, 2 * y);
        }
    }
}
