using System;
using System.Runtime.InteropServices;
using Accessibility;

public static class OrbitToolStrip {
    [DllImport("oleacc.dll")]
    private static extern int AccessibleObjectFromWindow(
        IntPtr hwnd, uint objectId, ref Guid iid,
        [MarshalAs(UnmanagedType.Interface)] out IAccessible result);

    [DllImport("oleacc.dll")]
    private static extern int AccessibleChildren(
        IAccessible container, int start, int count,
        [Out, MarshalAs(UnmanagedType.LPArray, SizeParamIndex = 2)] object[] children,
        out int obtained);

    public sealed class Item {
        internal IAccessible Owner;
        internal object Child;
        public string Name { get { return Owner.get_accName(Child); } }
        public string Description { get { return Owner.get_accDescription(Child); } }
        public string Action { get { return Owner.get_accDefaultAction(Child); } }
        public int State { get { return Convert.ToInt32(Owner.get_accState(Child)); } }
        public int[] Bounds {
            get {
                int x, y, width, height;
                Owner.accLocation(out x, out y, out width, out height, Child);
                return new[] { x, y, width, height };
            }
        }
        public void Invoke() { Owner.accDoDefaultAction(Child); }
    }

    public static Item[] Items(int handle) {
        Guid iid = typeof(IAccessible).GUID;
        IAccessible root;
        if (AccessibleObjectFromWindow(new IntPtr(handle), 0xFFFFFFFC, ref iid, out root) != 0)
            return new Item[0];
        var children = new object[root.accChildCount];
        int obtained;
        if (children.Length == 0 || AccessibleChildren(root, 0, children.Length, children, out obtained) < 0)
            return new Item[0];
        var items = new Item[obtained];
        for (int i = 0; i < obtained; i++) {
            var child = children[i] as IAccessible;
            items[i] = new Item { Owner = child ?? root, Child = child == null ? children[i] : 0 };
        }
        return items;
    }
}
