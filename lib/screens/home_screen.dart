import 'package:flutter/material.dart';
import '../data/database_helper.dart';
import '../models/ringkasan.dart';
import '../models/santri.dart';
import '../models/transaksi.dart';
import '../services/format_helper.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import 'santri_detail_screen.dart';
import 'santri_form_sheet.dart';
import 'settings_screen.dart';
import 'transaksi_form_sheet.dart';

enum _SantriFilter { semua, minus, berbatas }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  KasSummary _kas = KasSummary.empty;
  WaliProfile _profile = const WaliProfile();
  List<SantriWithBalance> _allSantri = [];
  _SantriFilter _filter = _SantriFilter.semua;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() => setState(() {}));
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final kas = await DatabaseHelper.instance.getKasSummary();
      final list = await DatabaseHelper.instance.getAllSantriWithBalance();
      final profile = await ProfileService.instance.loadProfile();
      if (!mounted) return;
      setState(() {
        _kas = kas;
        _profile = profile;
        _allSantri = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat data kas: $e';
        _loading = false;
      });
    }
  }

  List<SantriWithBalance> get _filteredSantri {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _allSantri.where((item) {
      if (_filter == _SantriFilter.minus && !item.isMinus) return false;
      if (_filter == _SantriFilter.berbatas &&
          item.santri.limitType == LimitType.none) {
        return false;
      }
      if (q.isNotEmpty) {
        final matchNama = item.santri.nama.toLowerCase().contains(q);
        final matchOrtu = item.santri.namaOrtu.toLowerCase().contains(q);
        return matchNama || matchOrtu;
      }
      return true;
    }).toList();
  }

  Future<void> _openAddSantri() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => const SantriFormSheet(),
    );
    if (ok == true) await _loadData();
  }

  Future<void> _openQuickTransaksi(
    SantriWithBalance info,
    TipeTransaksi tipe,
  ) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => TransaksiFormSheet(info: info, initialTipe: tipe),
    );
    if (ok == true) await _loadData();
  }

  Future<void> _openDetail(SantriWithBalance info) async {
    if (info.santri.id == null) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SantriDetailScreen(santriId: info.santri.id!),
      ),
    );
    if (changed == true) await _loadData();
  }

  Future<void> _openSettings() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
    if (changed == true) await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Image.asset(
                'assets/icon/app_icon_full.png',
                width: 28,
                height: 28,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Dompet Santri',
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (_profile.subtitleRingkas.isNotEmpty)
                    Text(
                      _profile.subtitleRingkas,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _openSettings,
            tooltip: 'Pengaturan, Laporan, dan Backup',
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSantri,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Tambah Santri'),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text(
              'Memuat catatan kas santri...',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 42, color: AppTheme.expenseRed),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _loadData,
                child: const Text('Muat Ulang'),
              ),
            ],
          ),
        ),
      );
    }

    final filtered = _filteredSantri;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          _KasSummaryCard(kas: _kas),
          const SizedBox(height: 16),
          if (_allSantri.isEmpty)
            _EmptySantriCard(onAdd: _openAddSantri)
          else ...[
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Cari nama santri atau orangtua...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        onPressed: _searchCtrl.clear,
                        tooltip: 'Bersihkan pencarian',
                        icon: const Icon(Icons.clear),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text('Semua (${_allSantri.length})'),
                    selected: _filter == _SantriFilter.semua,
                    onSelected: (_) => setState(() => _filter = _SantriFilter.semua),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text('Talangan/Minus (${_kas.jumlahMinus})'),
                    selected: _filter == _SantriFilter.minus,
                    onSelected: (_) => setState(() => _filter = _SantriFilter.minus),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Ada Batas Jajan'),
                    selected: _filter == _SantriFilter.berbatas,
                    onSelected: (_) => setState(() => _filter = _SantriFilter.berbatas),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(Icons.search_off, size: 36, color: AppTheme.textSecondary),
                      const SizedBox(height: 8),
                      const Text(
                        'Tidak ada santri yang cocok dengan filter atau pencarian.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < filtered.length; i++) ...[
                      _SantriRow(
                        info: filtered[i],
                        onTap: () => _openDetail(filtered[i]),
                        onTitip: () => _openQuickTransaksi(
                          filtered[i],
                          TipeTransaksi.titip,
                        ),
                        onAmbil: () => _openQuickTransaksi(
                          filtered[i],
                          TipeTransaksi.ambil,
                        ),
                      ),
                      if (i < filtered.length - 1) const Divider(),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _KasSummaryCard extends StatelessWidget {
  const _KasSummaryCard({required this.kas});

  final KasSummary kas;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.primary,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: Text(
                  'Total Saldo Titipan',
                  style: TextStyle(
                    color: Color(0xFFD6EDE4),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${kas.jumlahSantri} Santri',
                style: const TextStyle(
                  color: Color(0xFFD6EDE4),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            FormatHelper.rupiah(kas.totalSaldo),
            style: AppTheme.tabularNumber.copyWith(
              fontSize: 28,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0A543D),
              borderRadius: BorderRadius.circular(10),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tunai (di tangan)',
                          style: TextStyle(color: Color(0xFFD6EDE4), fontSize: 12),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          FormatHelper.rupiah(kas.totalTunai),
                          style: AppTheme.tabularNumber.copyWith(
                            color: Colors.white,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const VerticalDivider(
                    width: 24,
                    thickness: 1,
                    color: Color(0xFF287C60),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Transfer (rekening)',
                          style: TextStyle(color: Color(0xFFD6EDE4), fontSize: 12),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          FormatHelper.rupiah(kas.totalTransfer),
                          style: AppTheme.tabularNumber.copyWith(
                            color: Colors.white,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SantriRow extends StatelessWidget {
  const _SantriRow({
    required this.info,
    required this.onTap,
    required this.onTitip,
    required this.onAmbil,
  });

  final SantriWithBalance info;
  final VoidCallback onTap;
  final VoidCallback onTitip;
  final VoidCallback onAmbil;

  @override
  Widget build(BuildContext context) {
    final santri = info.santri;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            ExcludeSemantics(
              child: CircleAvatar(
                radius: 20,
                backgroundColor: info.isMinus ? AppTheme.expenseBg : AppTheme.primaryLight,
                child: Text(
                  santri.inisial,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: info.isMinus ? AppTheme.expenseRed : AppTheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    santri.nama,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        FormatHelper.rupiah(info.saldo),
                        style: AppTheme.tabularNumber.copyWith(
                          fontSize: 14,
                          color: info.isMinus
                              ? AppTheme.expenseRed
                              : AppTheme.incomeGreen,
                        ),
                      ),
                      if (info.isMinus)
                        const Text(
                          '(Talangan)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.expenseRed,
                          ),
                        ),
                    ],
                  ),
                  if (santri.limitType != LimitType.none && santri.limitAmount > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        'Jajan ${santri.limitType.label}: '
                        '${FormatHelper.rupiah(info.pemakaianPeriodeLimit)} / '
                        '${FormatHelper.rupiah(santri.limitAmount)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: info.isOverLimit
                              ? AppTheme.warningAmber
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              onPressed: onTitip,
              tooltip: 'Catat titipan masuk untuk ${santri.nama}',
              icon: const Icon(Icons.add_circle_outline, color: AppTheme.incomeGreen),
            ),
            const SizedBox(width: 2),
            IconButton(
              onPressed: onAmbil,
              tooltip: 'Catat ambil jajan untuk ${santri.nama}',
              icon: const Icon(Icons.remove_circle_outline, color: AppTheme.expenseRed),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptySantriCard extends StatelessWidget {
  const _EmptySantriCard({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const Icon(
              Icons.groups_outlined,
              size: 44,
              color: AppTheme.primary,
            ),
            const SizedBox(height: 12),
            const Text(
              'Belum ada santri terdaftar',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tambahkan nama santri terlebih dahulu untuk mulai mencatat uang titipan orangtua dan pengeluaran jajan harian.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Tambah Santri Pertama'),
            ),
          ],
        ),
      ),
    );
  }
}
